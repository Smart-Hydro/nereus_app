import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/features/org/data/team_repository.dart';

class TeamRequests extends ConsumerStatefulWidget {
  const TeamRequests({super.key, required this.team});
  final TeamData team;
  @override
  ConsumerState<TeamRequests> createState() => _RequestsState();
}

class _RequestsState extends ConsumerState<TeamRequests> {
  bool busy = false;
  Future<void> decide(TeamRequest item, bool approve) async {
    final team = widget.team;
    String? code;
    if (approve) {
      code = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text('Asignar rol a ${item.label}'),
          children: [
            for (final role in team.roles)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, role.code),
                child: Text(role.name),
              ),
          ],
        ),
      );
      if (code == null || !mounted) return;
    }
    final role = approve
        ? team.roles.firstWhere((r) => r.code == code).name
        : '';
    final ok = await confirmAction(
      context,
      title: approve ? 'Aprobar acceso' : 'Rechazar solicitud',
      message: approve
          ? '¿Dar acceso a ${item.email} como $role?'
          : '${item.email} no podrá volver a solicitar acceso automáticamente.',
      confirmLabel: approve ? 'Aprobar' : 'Rechazar',
      destructive: !approve,
    );
    if (!ok ||
        !mounted ||
        ref.read(teamProvider).value?.branchId != team.branchId) {
      return;
    }
    setState(() => busy = true);
    try {
      final repo = ref.read(teamRepositoryProvider);
      if (code != null) {
        await repo.approve(item.id, code);
      } else {
        await repo.reject(item.id);
      }
      if (!mounted) return;
      ref.invalidate(teamProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(approve ? 'Acceso aprobado' : 'Solicitud rechazada'),
        ),
      );
    } on Object catch (e) {
      if (mounted) showFriendlyError(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.team;
    if (t.requestError != null) {
      return GlassCard(
        child: ListTile(
          title: Text(t.requestError!),
          trailing: IconButton(
            tooltip: 'Reintentar',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(teamProvider),
          ),
        ),
      );
    }
    if (t.requests.isEmpty) {
      return const GlassCard(
        child: Text('No hay solicitudes de acceso pendientes.'),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in t.requests)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: GlassCard(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 8,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.label,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (item.label != item.email) Text(item.email),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: busy ? null : () => decide(item, false),
                        child: const Text('Rechazar'),
                      ),
                      FilledButton(
                        onPressed: busy || t.roles.isEmpty
                            ? null
                            : () => decide(item, true),
                        child: const Text('Aprobar'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
