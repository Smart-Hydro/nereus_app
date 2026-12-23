import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/crm/domain/kilde_edit_grant.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';
import 'package:nereus_app/features/org/data/team_repository.dart';

/// Permisos para editar casos de otros: por persona, por pareja y
/// derivaciones por caso. Todos ven todo; esto solo habilita la edición.
class TeamPermissions extends ConsumerStatefulWidget {
  const TeamPermissions({super.key, required this.team});

  final TeamData team;

  @override
  ConsumerState<TeamPermissions> createState() => _TeamPermissionsState();
}

class _TeamPermissionsState extends ConsumerState<TeamPermissions> {
  bool _busy = false;

  List<TeamMember> get _people => [
    for (final m in widget.team.members)
      if (m.isActive && !m.pending) m,
  ];

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(kildeEditGrantsProvider);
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

  Future<void> _add({required bool pair}) async {
    final result = await showDialog<({String grantee, String? target})>(
      context: context,
      builder: (_) => _GrantDialog(people: _people, pair: pair),
    );
    if (result == null || !mounted) return;
    await _run(
      () => ref
          .read(crmRepositoryProvider)
          .createEditGrant(
            granteeId: result.grantee,
            scope: pair ? EditGrantScope.user : EditGrantScope.all,
            targetUserId: result.target,
          ),
      'Permiso otorgado',
    );
  }

  Future<void> _revoke(KildeEditGrant grant) async {
    final ok = await confirmAction(
      context,
      title: 'Revocar permiso',
      message:
          '${grant.granteeLabel} dejará de poder editar. '
          'Podrá seguir viendo todos los casos.',
      confirmLabel: 'Revocar',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _run(
      () => ref.read(crmRepositoryProvider).revokeEditGrant(grant.id),
      'Permiso revocado',
    );
  }

  @override
  Widget build(BuildContext context) {
    final grants = ref.watch(kildeEditGrantsProvider);
    final theme = Theme.of(context);
    return grants.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => GlassCard(
        child: ListTile(
          title: Text(userFacingErrorMessage(error)),
          trailing: TextButton(
            onPressed: () => ref.invalidate(kildeEditGrantsProvider),
            child: const Text('Reintentar'),
          ),
        ),
      ),
      data: (rows) {
        List<KildeEditGrant> of(EditGrantScope s) => [
          for (final g in rows)
            if (g.scope == s) g,
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Todos ven todos los casos. Cada persona edita los suyos; aquí '
              'defines quién puede editar los de otros.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            _Section(
              title: 'Por persona',
              subtitle: 'Puede editar los casos de cualquiera.',
              actionLabel: 'Agregar',
              onAdd: _busy ? null : () => _add(pair: false),
              empty: 'Nadie tiene este permiso.',
              grants: of(EditGrantScope.all),
              onRevoke: _busy ? null : _revoke,
            ),
            _Section(
              title: 'Por pareja (reemplazos)',
              subtitle: 'Una persona puede editar los casos de otra.',
              actionLabel: 'Agregar',
              onAdd: _busy ? null : () => _add(pair: true),
              empty: 'No hay parejas definidas.',
              grants: of(EditGrantScope.user),
              onRevoke: _busy ? null : _revoke,
            ),
            _Section(
              title: 'Derivaciones por caso',
              subtitle:
                  'Se crean con «Derivar caso» en la oportunidad. La persona '
                  'toma el caso desde esa etapa hasta el cierre.',
              empty: 'No hay casos derivados.',
              grants: of(EditGrantScope.caseScope),
              onRevoke: _busy ? null : _revoke,
            ),
          ],
        );
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.subtitle,
    required this.empty,
    required this.grants,
    required this.onRevoke,
    this.actionLabel,
    this.onAdd,
  });

  final String title;
  final String subtitle;
  final String empty;
  final String? actionLabel;
  final VoidCallback? onAdd;
  final List<KildeEditGrant> grants;
  final void Function(KildeEditGrant grant)? onRevoke;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
              if (actionLabel != null)
                FilledButton.tonalIcon(
                  onPressed: onAdd,
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(actionLabel!),
                ),
            ],
          ),
          Text(subtitle, style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          if (grants.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(empty),
            )
          else
            for (final grant in grants)
              Card(
                child: ListTile(
                  title: Text(grant.granteeLabel),
                  subtitle: Text(
                    [
                      editGrantSummary(
                        scope: grant.scope.code,
                        targetLabel: grant.targetUserLabel,
                      ),
                      if (grant.validUntil != null)
                        'hasta ${grant.validUntil!.substring(0, 10)}',
                      if (grant.grantedByLabel != null)
                        'otorgado por ${grant.grantedByLabel}',
                    ].join(' · '),
                  ),
                  trailing: TextButton(
                    onPressed: onRevoke == null ? null : () => onRevoke!(grant),
                    child: const Text('Revocar'),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _GrantDialog extends StatefulWidget {
  const _GrantDialog({required this.people, required this.pair});

  final List<TeamMember> people;
  final bool pair;

  @override
  State<_GrantDialog> createState() => _GrantDialogState();
}

class _GrantDialogState extends State<_GrantDialog> {
  String? _grantee;
  String? _target;

  String _name(TeamMember m) => m.userName.isEmpty ? m.userEmail : m.userName;

  @override
  Widget build(BuildContext context) {
    final ready = _grantee != null && (!widget.pair || _target != null);
    return AlertDialog(
      title: Text(
        widget.pair ? 'Permiso por pareja' : 'Permiso por persona',
      ),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _grantee,
              decoration: InputDecoration(
                labelText: widget.pair ? 'Quién edita' : 'Persona',
              ),
              items: [
                for (final m in widget.people)
                  DropdownMenuItem(value: '${m.userId}', child: Text(_name(m))),
              ],
              onChanged: (v) => setState(() => _grantee = v),
            ),
            if (widget.pair) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _target,
                decoration: const InputDecoration(
                  labelText: 'Casos de quién',
                ),
                items: [
                  for (final m in widget.people)
                    if ('${m.userId}' != _grantee)
                      DropdownMenuItem(
                        value: '${m.userId}',
                        child: Text(_name(m)),
                      ),
                ],
                onChanged: (v) => setState(() => _target = v),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: ready
              ? () => Navigator.pop(context, (
                  grantee: _grantee!,
                  target: widget.pair ? _target : null,
                ))
              : null,
          child: const Text('Otorgar'),
        ),
      ],
    );
  }
}
