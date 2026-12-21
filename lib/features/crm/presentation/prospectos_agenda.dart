part of 'prospectos_screen.dart';

/// Agenda del día seleccionado. Tocar un evento abre la ficha de su prospecto.
class _Agenda extends StatelessWidget {
  const _Agenda({
    required this.day,
    required this.events,
    required this.onOpenLead,
  });

  final DateTime day;
  final List<LeadCalendarEvent> events;
  final ValueChanged<String> onOpenLead;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Agenda · ${NereusFormat.dateOf(day)}',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 6),
        if (events.isEmpty)
          Text('Sin eventos este día.', style: TextStyle(color: muted))
        else
          for (final e in events) _AgendaRow(event: e, onOpenLead: onOpenLead),
      ],
    );
  }
}

class _AgendaRow extends StatelessWidget {
  const _AgendaRow({required this.event, required this.onOpenLead});

  final LeadCalendarEvent event;
  final ValueChanged<String> onOpenLead;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    final tone = _eventTone(event);
    final time = event.datetime == null
        ? ''
        : NereusFormat.time(event.datetime);
    final who = [
      if ((event.leadName ?? '').isNotEmpty) event.leadName!,
      if ((event.assignedToName ?? '').isNotEmpty) event.assignedToName!,
    ].join(' · ');
    final leadId = event.leadId;
    final url = event.url ?? '';
    return InkWell(
      onTap: leadId != null
          ? () => onOpenLead(leadId)
          : url.isEmpty
          ? null
          : () => launchUrl(Uri.parse(url)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 3,
              height: 34,
              margin: const EdgeInsets.only(top: 2, right: 10),
              color: tone,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    style: TextStyle(
                      fontSize: 13,
                      decoration: event.done
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  Text(
                    [
                      if (time.isNotEmpty) time,
                      if (event.type == 'google')
                        event.calendarName ?? 'Google Calendar'
                      else
                        _typeLabel(event.type),
                      if (event.isOverdue && !event.done) 'vencido',
                      if (who.isNotEmpty) who,
                    ].join(' · '),
                    style: TextStyle(
                      fontSize: 12,
                      color: event.isOverdue && !event.done
                          ? NereusTokens.readable(context, NereusTokens.danger)
                          : muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _typeLabel(String type) => switch (type) {
    'contact' => 'contacto',
    'requirement' => 'acción',
    'survey' => 'levantamiento',
    'close' => 'cierre estimado',
    _ => 'actividad',
  };
}

/// Requerimientos programados del prospecto dentro de su ficha (30 días antes
/// y después de hoy). Los contactos y levantamientos agendados se ven en el
/// Calendario; aquí solo lo que es requerimiento.
class _LeadRequirements extends ConsumerWidget {
  const _LeadRequirements({required this.leadId});

  final String leadId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = DateTime.now();
    final from = today.subtract(const Duration(days: 30));
    final to = today.add(const Duration(days: 30));
    final events = ref.watch(
      calendarEventsProvider((
        from: LeadDateRange.isoDay(from),
        to: LeadDateRange.isoDay(to),
        leadId: leadId,
      )),
    );
    final requirements = [
      for (final e in events.value ?? const <LeadCalendarEvent>[])
        if (e.type == 'requirement') e,
    ];
    return AsyncBody(
      isLoading: events.isLoading && !events.hasValue,
      hasError: events.hasError && !events.hasValue,
      isEmpty: requirements.isEmpty,
      emptyMessage: 'Sin acciones programadas para este prospecto.',
      errorMessage: userFacingErrorMessage(events.error ?? 'Error'),
      isNetworkError: isNetworkFailure(events.error ?? 'Error'),
      onRetry: () => ref.invalidate(calendarEventsProvider),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          for (final e in requirements)
            _AgendaRow(event: e, onOpenLead: (_) {}),
        ],
      ),
    );
  }
}
