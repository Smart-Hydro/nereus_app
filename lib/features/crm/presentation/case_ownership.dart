import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/org/data/team_repository.dart';

/// Aviso fijo en la ficha de un caso que tiene otro responsable: de quién es,
/// si se puede editar y cuál es su próxima acción.
class CaseOwnerBanner extends StatelessWidget {
  const CaseOwnerBanner({
    super.key,
    required this.ownerLabel,
    required this.canEdit,
    this.nextAction,
  });

  final String? ownerLabel;
  final bool canEdit;
  final String? nextAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            canEdit ? Icons.swap_horiz : Icons.visibility_outlined,
            size: 18,
            color: scheme.onSecondaryContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  foreignCaseLabel(ownerLabel, canEdit: canEdit),
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  nextAction == null
                      ? 'Sin próxima acción agendada.'
                      : 'Próxima acción: $nextAction',
                  style: theme.textTheme.bodySmall,
                ),
                if (!canEdit)
                  Text(
                    'Para editarlo pide permiso o una derivación al Líder.',
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Antes de crear una acción sobre un caso ajeno: muestra las acciones
/// abiertas para no duplicar trabajo. Devuelve true si el usuario sigue.
Future<bool> confirmForeignAction(
  BuildContext context, {
  required String? ownerLabel,
  required List<FollowUpItem> items,
}) async {
  final open = openCaseActions(items);
  final owner = (ownerLabel ?? '').trim();
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(owner.isEmpty ? 'Caso de otra persona' : 'Caso de $owner'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                open.isEmpty
                    ? 'Este caso no tiene acciones abiertas.'
                    : 'Este caso ya tiene ${open.length} '
                          '${open.length == 1 ? 'acción abierta' : 'acciones abiertas'}. '
                          'Revisa que no se repita antes de crear otra.',
              ),
              const SizedBox(height: 8),
              for (final item in open.take(8))
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.radio_button_unchecked, size: 16),
                  title: Text(item.description),
                  subtitle: Text(
                    [
                      activityTypeLabel(item.activityType),
                      if (item.assignedToName != null) item.assignedToName!,
                    ].join(' · '),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Crear de todos modos'),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Deriva el caso desde su etapa actual hasta el cierre. Devuelve true si se
/// derivó.
Future<bool> showDeriveCaseDialog(
  BuildContext context,
  WidgetRef ref, {
  required OpportunityItem deal,
}) async {
  final done = await showDialog<bool>(
    context: context,
    builder: (_) => _DeriveCaseDialog(deal: deal),
  );
  return done ?? false;
}

class _DeriveCaseDialog extends ConsumerStatefulWidget {
  const _DeriveCaseDialog({required this.deal});

  final OpportunityItem deal;

  @override
  ConsumerState<_DeriveCaseDialog> createState() => _DeriveCaseDialogState();
}

class _DeriveCaseDialogState extends ConsumerState<_DeriveCaseDialog> {
  String? _granteeId;
  bool _reassign = true;
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    final grantee = _granteeId;
    if (grantee == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(crmRepositoryProvider)
          .deriveCase(widget.deal.id, granteeId: grantee, reassign: _reassign);
      if (mounted) Navigator.pop(context, true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = userFacingErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final team = ref.watch(teamProvider);
    final myId = ref.watch(sessionProvider).value?.user?.id;
    final people = [
      for (final m in team.value?.members ?? const <TeamMember>[])
        if (m.isActive && !m.pending && m.userId != myId) m,
    ];
    final stage = widget.deal.stageName ?? 'la etapa actual';
    return AlertDialog(
      title: const Text('Derivar caso'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'La persona que elijas toma el caso desde $stage hasta el '
              'cierre.',
            ),
            const SizedBox(height: 12),
            if (team.isLoading)
              const LinearProgressIndicator()
            else
              DropdownButtonFormField<String>(
                initialValue: _granteeId,
                decoration: const InputDecoration(labelText: 'Persona'),
                items: [
                  for (final m in people)
                    DropdownMenuItem(
                      value: '${m.userId}',
                      child: Text(
                        m.userName.isEmpty ? m.userEmail : m.userName,
                      ),
                    ),
                ],
                onChanged: _busy ? null : (v) => setState(() => _granteeId = v),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Pasarle la responsabilidad'),
              subtitle: const Text(
                'Si lo apagas, solo recibe permiso para editar el caso.',
              ),
              value: _reassign,
              onChanged: _busy ? null : (v) => setState(() => _reassign = v),
            ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _busy || _granteeId == null ? null : _submit,
          child: const Text('Derivar caso'),
        ),
      ],
    );
  }
}
