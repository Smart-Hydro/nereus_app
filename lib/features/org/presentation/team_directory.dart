import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/org/data/team_repository.dart';
import 'package:nereus_app/features/org/presentation/team_permissions.dart';
import 'package:nereus_app/features/org/presentation/team_editor.dart';
import 'package:nereus_app/features/org/presentation/team_requests.dart';

class TeamScreen extends ConsumerStatefulWidget {
  const TeamScreen({super.key});
  @override
  ConsumerState<TeamScreen> createState() => _TeamState();
}

class _TeamState extends ConsumerState<TeamScreen> {
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(teamProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1480),
          child: state.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(userFacingErrorMessage(e)),
                  TextButton(
                    onPressed: () => ref.invalidate(teamProvider),
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
            data: (team) =>
                _Directory(key: ValueKey(team.branchId), team: team),
          ),
        ),
      ),
    );
  }
}

class _Directory extends ConsumerStatefulWidget {
  const _Directory({super.key, required this.team});
  final TeamData team;
  @override
  ConsumerState<_Directory> createState() => _DirectoryState();
}

class _DirectoryState extends ConsumerState<_Directory> {
  String search = '';
  String? filter;
  bool inactive = false;
  @override
  Widget build(BuildContext context) {
    final t = widget.team;
    final theme = Theme.of(context);
    final roles =
        t.members
            .map((m) => m.roleName)
            .where((r) => r.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    final term = search.trim().toLowerCase();
    final selected = roles.contains(filter) ? filter : null;
    final rows = t.members
        .where(
          (m) =>
              (m.isActive != inactive) &&
              (selected == null || m.roleName == selected) &&
              [
                m.userName,
                m.userEmail,
                m.roleName,
                m.roleCode,
              ].any((v) => v.toLowerCase().contains(term)),
        )
        .toList();
    final invites = t.members.where((m) => m.pending && m.isActive).toList();
    final showPermissions = canManageEditGrants(
      ref.watch(sessionProvider).value?.currentBranch?.roleCode,
    );
    final tabs = [
      'Directorio',
      if (t.canReviewRequests) 'Solicitudes (${t.requests.length})',
      if (t.canManage) ...['Invitaciones (${invites.length})', 'Roles'],
      if (showPermissions) 'Permisos',
    ];
    Widget people(List<TeamMember> items, String empty) => items.isEmpty
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: 36),
            child: Center(child: Text(empty)),
          )
        : LayoutBuilder(
            builder: (context, box) {
              final cols = ((box.maxWidth + 16) / 340).floor().clamp(1, 4);
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  for (final m in items)
                    SizedBox(
                      width: (box.maxWidth - 16 * (cols - 1)) / cols,
                      child: _Person(
                        member: m,
                        open: t.canManage
                            ? () => showTeamEditor(context, ref, t, member: m)
                            : null,
                      ),
                    ),
                ],
              );
            },
          );
    Widget page(List<Widget> children) =>
        ListView(padding: const EdgeInsets.all(16), children: children);
    return DefaultTabController(
      length: tabs.length,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Integrantes (${t.members.where((m) => m.isActive).length})',
                  style: theme.textTheme.titleLarge,
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    IconButton(
                      tooltip: 'Actualizar equipo',
                      onPressed: () => ref.invalidate(teamProvider),
                      icon: const Icon(Icons.refresh),
                    ),
                    if (t.canManage) ...[
                      OutlinedButton.icon(
                        onPressed: () =>
                            showTeamEditor(context, ref, t, invite: true),
                        icon: const Icon(Icons.mail_outline),
                        label: const Text('Invitar'),
                      ),
                      FilledButton.icon(
                        onPressed: () => showTeamEditor(context, ref, t),
                        icon: const Icon(Icons.person_add_alt_1),
                        label: const Text('Crear usuario'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (tabs.length > 1)
            TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [for (final name in tabs) Tab(text: name)],
            ),
          Expanded(
            child: TabBarView(
              children: [
                page([
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 350,
                        child: TextFormField(
                          initialValue: search,
                          onChanged: (v) => setState(() => search = v),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: NereusTokens.panel(context),
                            prefixIcon: const Icon(Icons.search),
                            hintText: 'Buscar por nombre, correo o rol',
                          ),
                        ),
                      ),
                      if (t.canManage)
                        SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(value: false, label: Text('Activos')),
                            ButtonSegment(
                              value: true,
                              label: Text('Inactivos'),
                            ),
                          ],
                          selected: {inactive},
                          onSelectionChanged: (v) =>
                              setState(() => inactive = v.first),
                        ),
                    ],
                  ),
                  if (roles.length > 1) ...[
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final r in <String?>[null, ...roles])
                          ChoiceChip(
                            label: Text(
                              r ?? 'Todos',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: selected == r
                                    ? theme.colorScheme.onPrimary
                                    : theme.colorScheme.onSurface,
                              ),
                            ),
                            selectedColor: theme.colorScheme.primary,
                            checkmarkColor: theme.colorScheme.onPrimary,
                            selected: selected == r,
                            onSelected: (on) =>
                                setState(() => filter = on ? r : null),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  people(
                    rows,
                    term.isNotEmpty || selected != null
                        ? 'No hay coincidencias.'
                        : inactive
                        ? 'No hay usuarios inactivos.'
                        : 'No hay usuarios activos.',
                  ),
                ]),
                if (t.canReviewRequests) page([TeamRequests(team: t)]),
                if (t.canManage) ...[
                  page([people(invites, 'No hay invitaciones pendientes.')]),
                  page([
                    const Text(
                      'Para cambiar el rol de una persona, abre su ficha en el directorio.',
                    ),
                    const SizedBox(height: 12),
                    for (final role in t.roles)
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.badge_outlined),
                          title: Text(role.name),
                          subtitle: Text(
                            '${t.members.where((m) => m.roleCode == role.code && m.isActive).length} integrantes activos',
                          ),
                          onTap: () => showDialog<void>(
                            context: context,
                            builder: (context) => SimpleDialog(
                              title: Text(role.name),
                              children: [
                                for (final m in t.members.where(
                                  (m) => m.roleCode == role.code,
                                ))
                                  ListTile(
                                    title: Text(m.userName),
                                    subtitle: Text(m.userEmail),
                                  ),
                                SimpleDialogOption(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text('Cerrar'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ]),
                ],
                if (showPermissions) page([TeamPermissions(team: t)]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Person extends StatelessWidget {
  const _Person({required this.member, required this.open});
  final TeamMember member;
  final VoidCallback? open;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = member.userName.trim();
    final email = member.userEmail.trim();
    final parts = name.split(RegExp(r'\s+'));
    final initials = name.isEmpty
        ? '?'
        : (parts.first.characters.first +
                  (parts.length > 1 ? parts.last.characters.first : ''))
              .toUpperCase();
    final color = member.roleCode.contains('LEAD') || member.roleCode == 'OWNER'
        ? NereusTokens.hydroOlive
        : NereusTokens.hydroBlue;
    return GlassCard(
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: Color.alphaBlend(
                  color.withValues(alpha: .13),
                  Colors.white,
                ),
                foregroundColor: NereusTokens.navy,
                child: Text(
                  initials,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? 'Usuario' : name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      member.roleName.isEmpty
                          ? member.roleCode
                          : member.roleName,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: NereusTokens.readable(context, color),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!member.isActive || member.pending)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                !member.isActive ? 'Acceso suspendido' : 'Invitación pendiente',
                style: theme.textTheme.labelMedium,
              ),
            ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          Row(
            children: [
              Icon(
                Icons.mail_outline_rounded,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Tooltip(
                  message: email,
                  child: Text(
                    email.isEmpty ? 'Sin correo' : email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ),
              if (email.isNotEmpty)
                IconButton(
                  tooltip: 'Copiar correo',
                  icon: const Icon(Icons.copy_rounded, size: 17),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: email));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Correo copiado'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}
