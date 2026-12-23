import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/catalog/providers/journey_providers.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';

const _kildeRoleLabels = {
  'KILDE_SALES_REP': 'Ejecutivo',
  'KILDE_SALES_LEAD': 'Líder',
};

/// Solicitudes de acceso pendientes (cuentas @smarthydro.cl que entraron con
/// Google sin usuario). Solo la ve quien gestiona el equipo.
class KildeAccessRequestsSection extends ConsumerWidget {
  const KildeAccessRequestsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(sessionProvider).value?.currentBranch?.roleCode;
    if (role != null && !kildeSeesTeam(role)) return const SizedBox.shrink();
    final state = ref.watch(kildeAccessRequestsProvider);
    final rows = state.value ?? const <KildeAccessRequest>[];
    if (state.hasValue && !state.hasError && rows.isEmpty) {
      return ListTile(
        leading: const Icon(
          Icons.check_circle_outline,
          color: Color(0xff139878),
        ),
        title: const Text('No hay solicitudes de acceso pendientes.'),
        trailing: IconButton(
          tooltip: 'Actualizar solicitudes',
          onPressed: () => ref.invalidate(kildeAccessRequestsProvider),
          icon: const Icon(Icons.refresh_rounded),
        ),
      );
    }
    final ink = NereusTokens.text(context);
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.person_add_alt_1_outlined, color: ink),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  state.hasValue
                      ? 'Solicitudes de acceso (${rows.length})'
                      : 'Solicitudes de acceso',
                  style: TextStyle(
                    color: ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Actualizar solicitudes',
                onPressed: () => ref.invalidate(kildeAccessRequestsProvider),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (state.isLoading && !state.hasValue)
            const LinearProgressIndicator()
          else if (state.hasError)
            Text(
              'No se pudieron cargar las solicitudes: ${userFacingErrorMessage(state.error!)}',
            ),
          for (final row in rows) ...[
            _AccessRequestTile(request: row),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _AccessRequestTile extends ConsumerStatefulWidget {
  const _AccessRequestTile({required this.request});

  final KildeAccessRequest request;

  @override
  ConsumerState<_AccessRequestTile> createState() => _AccessRequestTileState();
}

class _AccessRequestTileState extends ConsumerState<_AccessRequestTile> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(kildeAccessRequestsProvider);
      ref.invalidate(kildeTeamProvider);
      ref.invalidate(branchMembersProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(done)));
    } on Object catch (error) {
      if (mounted) showFriendlyError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _approve() async {
    final request = widget.request;
    final roleCode = await showDialog<String>(
      context: context,
      builder: (_) => _ApproveDialog(request: request),
    );
    if (roleCode == null) return;
    final repo = ref.read(crmRepositoryProvider);
    await _run(
      () => repo.approveAccessRequest(request.id, roleCode),
      '${request.label} ya puede entrar como ${_kildeRoleLabels[roleCode]}.',
    );
  }

  Future<void> _reject() async {
    final request = widget.request;
    final ok = await confirmAction(
      context,
      title: 'Rechazar solicitud',
      message:
          '${request.email} no podrá entrar a Nereus ni volver a pedir acceso. '
          'Si cambias de opinión, tendrás que crearle el usuario a mano.',
      confirmLabel: 'Rechazar',
      destructive: true,
    );
    if (!ok) return;
    final repo = ref.read(crmRepositoryProvider);
    await _run(
      () => repo.rejectAccessRequest(request.id),
      'Rechazaste la solicitud de ${request.email}.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    final hasName = request.fullName.trim().isNotEmpty;
    return Card(
      color: NereusTokens.panel(context),
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: NereusTokens.hairline(context)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  request.label,
                  style: TextStyle(
                    color: NereusTokens.text(context),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (hasName)
                  Text(
                    request.email,
                    style: TextStyle(
                      color: NereusTokens.text(context),
                      fontSize: 13,
                    ),
                  ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(
                  onPressed: _busy ? null : _reject,
                  child: const Text('Rechazar'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _busy ? null : _approve,
                  child: const Text('Aprobar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ApproveDialog extends StatefulWidget {
  const _ApproveDialog({required this.request});

  final KildeAccessRequest request;

  @override
  State<_ApproveDialog> createState() => _ApproveDialogState();
}

class _ApproveDialogState extends State<_ApproveDialog> {
  String _role = 'KILDE_SALES_REP';

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Aprobar acceso'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('¿Con qué rol entra ${widget.request.email}?'),
          const SizedBox(height: 12),
          RadioGroup<String>(
            groupValue: _role,
            onChanged: (value) => setState(() => _role = value ?? _role),
            child: Column(
              children: [
                for (final entry in _kildeRoleLabels.entries)
                  RadioListTile<String>(
                    value: entry.key,
                    title: Text(entry.value),
                    contentPadding: EdgeInsets.zero,
                  ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _role),
          child: const Text('Aprobar'),
        ),
      ],
    );
  }
}
