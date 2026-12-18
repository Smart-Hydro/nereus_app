part of 'prospectos_screen.dart';

const _columnColors = {
  LeadColumn.notContacted: NereusTokens.slateMuted,
  LeadColumn.withRequirement: NereusTokens.hydroBlue,
  LeadColumn.closedRequirement: NereusTokens.mint,
  LeadColumn.withoutRequirement: NereusTokens.amber,
  LeadColumn.converted: NereusTokens.emerald,
  LeadColumn.lost: NereusTokens.danger,
};

const _columnIcons = {
  LeadColumn.notContacted: Icons.hourglass_empty_rounded,
  LeadColumn.withRequirement: Icons.assignment_outlined,
  LeadColumn.closedRequirement: Icons.assignment_turned_in_outlined,
  LeadColumn.withoutRequirement: Icons.do_not_disturb_alt_outlined,
  LeadColumn.converted: Icons.trending_up_rounded,
  LeadColumn.lost: Icons.archive_outlined,
};

class _LeadBoard extends StatelessWidget {
  const _LeadBoard({
    required this.items,
    required this.canWrite,
    required this.actions,
    required this.onEdit,
    required this.onOpen,
  });

  final List<LeadItem> items;
  final bool canWrite;
  final _LeadActions actions;
  final ValueChanged<LeadItem> onEdit;
  final ValueChanged<LeadItem> onOpen;

  @override
  Widget build(BuildContext context) {
    final wide = context.screenWidth >= 960;
    final byColumn = {
      for (final column in LeadColumn.values) column: <LeadItem>[],
    };
    for (final lead in items) {
      byColumn[leadColumnOf(lead)]!.add(lead);
    }

    Widget column(LeadColumn target) {
      final leads = byColumn[target]!;
      return KanbanColumn<LeadItem>(
        key: ValueKey(target),
        title: target.label,
        icon: _columnIcons[target],
        color: _columnColors[target]!,
        summary:
            '${leads.length} ${leads.length == 1 ? 'prospecto' : 'prospectos'}',
        emptyText: 'Sin prospectos',
        indicators: _ColumnAlerts(stats: leadColumnStatsOf(leads)),
        scrollable: wide,
        canAccept: (lead) =>
            canWrite &&
            leadMoveTargets(lead, leadColumnOf(lead)).contains(target),
        onAccept: (lead) => actions.move(lead, target),
        children: [
          for (final lead in leads)
            _BoardCard(
              key: ValueKey(lead.id),
              lead: lead,
              column: target,
              canWrite: canWrite,
              draggable: wide,
              actions: actions,
              onEdit: () => onEdit(lead),
              onOpen: () => onOpen(lead),
            ),
        ],
      );
    }

    if (wide) {
      return KanbanColumns(
        count: LeadColumn.values.length,
        noun: 'columnas',
        minWidth: 200,
        builder: (context, index) => column(LeadColumn.values[index]),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [for (final target in LeadColumn.values) column(target)],
    );
  }
}

/// Chips de alerta bajo el título de la columna.
class _ColumnAlerts extends StatelessWidget {
  const _ColumnAlerts({required this.stats});

  final LeadColumnStats stats;

  @override
  Widget build(BuildContext context) {
    if (stats.isEmpty) return const SizedBox.shrink();
    Widget chip(IconData icon, String label, Color base) {
      final color = NereusTokens.readable(context, base);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      );
    }

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        if (stats.overdue > 0)
          chip(
            KildeIcons.alert,
            '${stats.overdue} vencido${stats.overdue == 1 ? '' : 's'}',
            NereusTokens.danger,
          ),
        if (stats.stale > 0)
          chip(
            KildeIcons.due,
            '${stats.stale} sin contacto +$leadStaleDays d',
            NereusTokens.amber,
          ),
      ],
    );
  }
}
