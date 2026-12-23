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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          calendarDayLabel(day),
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        if (events.isEmpty)
          const CalendarEmpty(message: 'Sin eventos este día.')
        else
          for (final e in events)
            CalendarEventTile(event: e, onOpenLead: onOpenLead),
      ],
    );
  }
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
            CalendarEventTile(event: e, onOpenLead: (_) {}),
        ],
      ),
    );
  }
}
