part of 'prospectos_screen.dart';

/// Lista compacta de esfuerzo por cliente o prospecto del período visible.
/// Cada fila muestra su barra; al expandirla aparecen sus requerimientos.
/// Mide cantidad de acciones, no horas ni dinero.
class _EffortList extends StatefulWidget {
  const _EffortList({
    required this.events,
    required this.leads,
    required this.onOpenLead,
  });

  final List<LeadCalendarEvent> events;
  final List<LeadItem> leads;
  final ValueChanged<String> onOpenLead;

  @override
  State<_EffortList> createState() => _EffortListState();
}

class _EffortListState extends State<_EffortList> {
  var _most = true;

  @override
  Widget build(BuildContext context) {
    final columns = effortColumns(
      events: widget.events,
      leads: widget.leads,
      most: _most,
    );
    final max = columns.fold<int>(
      0,
      (best, c) => c.effort > best ? c.effort : best,
    );
    final muted = inkOf(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('Más esfuerzo')),
                ButtonSegment(value: false, label: Text('Menos esfuerzo')),
              ],
              selected: {_most},
              showSelectedIcon: false,
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
              ),
              onSelectionChanged: (value) =>
                  setState(() => _most = value.first),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Cuenta acciones del período (requerimientos, contactos y '
          'actividades realizadas). No mide horas ni dinero.',
          style: TextStyle(fontSize: 11, color: muted),
        ),
        const SizedBox(height: 6),
        if (columns.isEmpty)
          Text(
            'Sin acciones en el período visible.',
            style: TextStyle(color: muted),
          )
        else
          for (final column in columns)
            _EffortClientTile(
              column: column,
              max: max,
              onOpenLead: widget.onOpenLead,
            ),
      ],
    );
  }
}

class _EffortClientTile extends StatelessWidget {
  const _EffortClientTile({
    required this.column,
    required this.max,
    required this.onOpenLead,
  });

  final EffortColumn column;
  final int max;
  final ValueChanged<String> onOpenLead;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    final ratio = max == 0 ? 0.0 : column.effort / max;
    // Se listan exactamente las acciones que suman al conteo, la más
    // reciente primero.
    final actions = [...column.actions]
      ..sort(
        (a, b) =>
            (_dayOf(b) ?? DateTime(0)).compareTo(_dayOf(a) ?? DateTime(0)),
      );
    final summary = [
      for (final (type, one, many) in const [
        ('requirement', 'requerimiento', 'requerimientos'),
        ('contact', 'contacto', 'contactos'),
        ('activity', 'actividad', 'actividades'),
      ])
        if (column.countOf(type) > 0)
          '${column.countOf(type)} ${column.countOf(type) == 1 ? one : many}',
    ].join(' · ');
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(left: 4, bottom: 6),
        shape: const Border(),
        collapsedShape: const Border(),
        title: Row(
          children: [
            Expanded(
              child: Text(
                column.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              '${column.effort} ${column.effort == 1 ? 'acción' : 'acciones'}',
              style: TextStyle(fontSize: 12, color: muted),
            ),
            IconButton(
              tooltip: 'Abrir ficha',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.open_in_new, size: 16),
              onPressed: () => onOpenLead(column.leadId),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4, right: 40),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: ratio, minHeight: 6),
          ),
        ),
        children: [
          if (actions.isEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Sin acciones en el período.',
                style: TextStyle(fontSize: 12, color: muted),
              ),
            )
          else ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  summary,
                  style: TextStyle(fontSize: 11.5, color: muted),
                ),
              ),
            ),
            for (final event in actions)
              _EffortEventTile(event: event, onOpen: onOpenLead),
          ],
        ],
      ),
    );
  }
}

class _EffortEventTile extends StatelessWidget {
  const _EffortEventTile({required this.event, required this.onOpen});

  final LeadCalendarEvent event;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    final overdue = event.isOverdue && !event.done;
    final day = _dayOf(event);
    final who = (event.assignedToName ?? '').trim();
    final typeLabel = switch (event.type) {
      'requirement' => 'Requerimiento',
      'contact' => 'Contacto',
      _ => 'Actividad',
    };
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: event.leadId == null ? null : () => onOpen(event.leadId!),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 3,
              height: 28,
              decoration: BoxDecoration(
                color: overdue ? NereusTokens.danger : NereusTokens.hydroBlue,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title.isEmpty ? typeLabel : event.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                  Text(
                    [
                      typeLabel,
                      if (day != null) NereusFormat.dateOf(day),
                      if (overdue) 'Vencido',
                      if (who.isNotEmpty) who,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: overdue ? NereusTokens.danger : muted,
                    ),
                  ),
                ],
              ),
            ),
            if (event.priority.isNotEmpty && event.priority != 'NORMAL')
              LeadPriorityChip(priority: event.priority),
          ],
        ),
      ),
    );
  }
}
