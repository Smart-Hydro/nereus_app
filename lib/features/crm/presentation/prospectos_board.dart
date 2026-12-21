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
    required this.order,
    required this.onReorder,
    this.tour,
    required this.items,
    required this.canWrite,
    required this.actions,
    required this.onEdit,
    required this.onOpen,
  });

  final List<LeadColumn> order;
  final ValueChanged<List<LeadColumn>>? onReorder;
  final _ProspectosTourKeys? tour;
  final List<LeadItem> items;
  final bool canWrite;
  final _LeadActions actions;
  final ValueChanged<LeadItem> onEdit;
  final ValueChanged<LeadItem> onOpen;

  @override
  Widget build(BuildContext context) {
    final wide = context.screenWidth >= 960;
    final byColumn = {
      for (final column in order) column: <LeadItem>[],
    };
    for (final lead in items) {
      byColumn[leadColumnOf(lead)]!.add(lead);
    }

    // La primera tarjeta del tablero es la que muestra el recorrido.
    final firstLead = [
      for (final column in order) ...byColumn[column]!,
    ].firstOrNull;

    Widget column(LeadColumn target) {
      final leads = byColumn[target]!;
      final built = KanbanColumn<LeadItem>(
        key: ValueKey(target),
        title: target.label,
        headerBuilder: wide && onReorder != null
            ? (header) => _dragHeader(target, header)
            : null,
        icon: _columnIcons[target],
        color: _columnColors[target]!,
        summary:
            '${leads.length} ${leads.length == 1 ? 'prospecto' : 'prospectos'}',
        emptyText: 'Sin prospectos',
        indicators: _ColumnAlerts(stats: leadColumnStatsOf(leads)),
        inlineIndicators: true,
        scrollable: wide,
        canAccept: (lead) =>
            canWrite &&
            leadMoveTargets(lead, leadColumnOf(lead)).contains(target),
        onAccept: (lead) => actions.move(lead, target),
        children: [
          for (final lead in leads)
            KeyedSubtree(
              key: ValueKey(lead.id),
              child: _BoardCard(
                key: lead == firstLead ? tour?.firstCard : null,
                lead: lead,
                column: target,
                canWrite: canWrite,
                draggable: wide,
                actions: actions,
                onEdit: () => onEdit(lead),
                onOpen: () => onOpen(lead),
              ),
            ),
        ],
      );
      final key = tour?.columns[target];
      final child = key == null ? built : KeyedSubtree(key: key, child: built);
      if (!wide || onReorder == null) return child;
      return DragTarget<LeadColumn>(
        onWillAcceptWithDetails: (details) => details.data != target,
        onAcceptWithDetails: (details) {
          final next = order.toList()..remove(details.data);
          next.insert(order.indexOf(target), details.data);
          onReorder!(next);
        },
        builder: (context, candidates, _) {
          final active = candidates.isNotEmpty;
          final color = Theme.of(context).colorScheme.primary;
          return DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: active ? color.withValues(alpha: 0.09) : null,
              border: active ? Border.all(color: color, width: 2) : null,
            ),
            child: child,
          );
        },
      );
    }

    if (wide) {
      return KanbanColumns(
        count: order.length,
        columnKeys: [for (final c in order) ValueKey(c.name)],
        noun: 'columnas',
        minWidth: 200,
        builder: (context, index) => column(order[index]),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [for (final target in order) column(target)],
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
    Widget chip(IconData icon, int count, String tooltip, Color base) {
      final color = NereusTokens.badgeInk(context, base);
      return Tooltip(
        message: tooltip,
        child: Semantics(
          label: tooltip,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: base.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 12, color: color),
                const SizedBox(width: 4),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (stats.overdue > 0)
          chip(
            KildeIcons.alert,
            stats.overdue,
            '${stats.overdue} vencido${stats.overdue == 1 ? '' : 's'}',
            NereusTokens.danger,
          ),
        if (stats.overdue > 0 && stats.stale > 0) const SizedBox(width: 6),
        if (stats.stale > 0)
          chip(
            KildeIcons.due,
            stats.stale,
            '${stats.stale} sin contacto hace más de $leadStaleDays días',
            NereusTokens.amber,
          ),
      ],
    );
  }
}
