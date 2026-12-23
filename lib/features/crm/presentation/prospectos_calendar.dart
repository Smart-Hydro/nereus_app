part of 'prospectos_screen.dart';

/// Calendario de actividades: vistas Día, Semana, Mes y Agenda, con la agenda
/// del día y el resumen al lado (escritorio) o debajo (teléfono).
class _CalendarView extends ConsumerStatefulWidget {
  const _CalendarView({
    required this.onOpenLead,
    this.leads = const [],
    this.localEvents,
  });

  /// Eventos ya calculados (Pipeline). Sin ellos se piden a la API.
  final List<LeadCalendarEvent>? localEvents;

  final ValueChanged<String> onOpenLead;

  /// Prospectos cargados: se usa su empresa para agrupar el tablero.
  final List<LeadItem> leads;

  @override
  ConsumerState<_CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends ConsumerState<_CalendarView> {
  var _scope = CalendarScope.month;
  var _showApp = true;
  late DateTime _selected = calendarToday();

  void _move(int delta) =>
      setState(() => _selected = calendarShift(_scope, _selected, delta));

  @override
  Widget build(BuildContext context) {
    final wide =
        MediaQuery.sizeOf(context).width >= CalendarPanels.wideBreakpoint;
    final twoMonths = wide && _scope == CalendarScope.month;
    final (first, last) = calendarSpan(_scope, _selected, twoMonths: twoMonths);
    final local = widget.localEvents;
    final events = local != null
        ? AsyncData(local)
        : ref.watch(
            calendarEventsProvider((
              from: LeadDateRange.isoDay(first),
              to: LeadDateRange.isoDay(last),
              leadId: null,
            )),
          );
    final appEvents = events.value ?? const <LeadCalendarEvent>[];
    // Solo el calendario de Prospectos (API) mezcla calendarios de Google.
    final withGoogle = local == null;
    final google = withGoogle
        ? _googleEvents(
            ref,
            LeadDateRange.isoDay(first),
            LeadDateRange.isoDay(last),
          )
        : const <LeadCalendarEvent>[];
    final all = [if (_showApp) ...appEvents, ...google];
    void select(DateTime day) => setState(() => _selected = day);
    final view = switch (_scope) {
      CalendarScope.month when twoMonths => _TwoMonthsGrid(
        first: DateTime(_selected.year, _selected.month),
        selected: _selected,
        events: all,
        onSelect: select,
      ),
      CalendarScope.month => CalendarMonthGrid(
        month: _selected,
        selected: _selected,
        events: all,
        onSelect: select,
      ),
      CalendarScope.week => CalendarWeekView(
        first: first,
        selected: _selected,
        events: all,
        onSelect: select,
        onOpenLead: widget.onOpenLead,
      ),
      CalendarScope.day => CalendarDayView(
        day: _selected,
        events: all,
        onOpenLead: widget.onOpenLead,
      ),
      CalendarScope.agenda => CalendarAgendaList(
        first: first,
        selected: _selected,
        events: all,
        onSelect: select,
        onOpenLead: widget.onOpenLead,
      ),
    };
    final filters = withGoogle
        ? GoogleCalendarBar(
            showApp: _showApp,
            onToggleApp: () => setState(() => _showApp = !_showApp),
          )
        : null;
    final header = CalendarToolbar(
      scope: _scope,
      label: calendarPeriodLabel(_scope, _selected),
      onScope: (s) => setState(() => _scope = s),
      onPrev: () => _move(-1),
      onNext: () => _move(1),
      onToday: () => select(calendarToday()),
    );
    // Cambio de período o de vista: fundido corto con desplazamiento mínimo.
    Widget animated(Widget child) => AnimatedSwitcher(
      duration: Motion.of(context, Motion.base),
      switchInCurve: Motion.baseCurve,
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.015),
            end: Offset.zero,
          ).animate(anim),
          child: child,
        ),
      ),
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [...previous, ?current],
      ),
      child: KeyedSubtree(
        key: ValueKey(
          '${_scope.name}-${_selected.year}-${_selected.month}'
          '${_scope == CalendarScope.month ? '' : '-${_selected.day}'}',
        ),
        child: child,
      ),
    );
    Widget body() => AsyncBody(
      isLoading: events.isLoading && !events.hasValue,
      hasError: events.hasError && !events.hasValue,
      isEmpty: !events.hasValue,
      skeleton: const CalendarSkeleton(),
      errorMessage: userFacingErrorMessage(events.error ?? 'Error'),
      isNetworkError: isNetworkFailure(events.error ?? 'Error'),
      onRetry: () => ref.invalidate(calendarEventsProvider),
      child: animated(view),
    );
    // Escritorio: el calendario ocupa el cuadro completo (alto acotado).
    // Móvil: columna compacta dentro de una lista.
    final calendar = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        if (filters != null) ...[const SizedBox(height: 8), filters],
        const SizedBox(height: 8),
        body(),
      ],
    );
    final calendarFill = Column(
      mainAxisSize: MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        if (filters != null) ...[const SizedBox(height: 8), filters],
        const SizedBox(height: 8),
        Expanded(
          child: _scope == CalendarScope.month
              ? body()
              : SingleChildScrollView(child: body()),
        ),
      ],
    );
    return CalendarPanels(
      effortTitle: local != null ? 'Resumen' : 'Esfuerzo por cliente',
      calendar: calendar,
      calendarFill: wide ? calendarFill : null,
      agenda: _Agenda(
        day: _selected,
        events: calendarEventsOn(all, _selected),
        onOpenLead: widget.onOpenLead,
      ),
      effort: local != null
          ? _DealsPeriod(events: all, first: first, last: last)
          : _EffortList(
              events: appEvents,
              leads: widget.leads,
              onOpenLead: widget.onOpenLead,
            ),
    );
  }

  /// Eventos de los calendarios de Google visibles, como eventos de agenda.
  List<LeadCalendarEvent> _googleEvents(WidgetRef ref, String from, String to) {
    final calendars = ref.watch(googleCalendarsProvider).value;
    if (calendars == null || calendars.visibleIds.isEmpty) return const [];
    final rows = ref
        .watch(
          googleCalendarEventsProvider((
            from: from,
            to: to,
            ids: calendars.visibleIds.join(','),
          )),
        )
        .value;
    return [
      for (final g in rows ?? const <GoogleCalendarEvent>[])
        if (g.start != null)
          LeadCalendarEvent(
            id: 'google-${g.calendarId}-${g.id}',
            type: 'google',
            title: g.title,
            date: g.allDay
                ? DateTime(g.start!.year, g.start!.month, g.start!.day)
                : null,
            datetime: g.allDay ? null : g.start,
            calendarName: g.calendarName,
            colorHex: g.colorHex,
            url: g.htmlLink,
          ),
    ];
  }
}

DateTime? _dayOf(LeadCalendarEvent e) => calendarDayOf(e);

/// Resumen del período visible del calendario del Pipeline.
class _DealsPeriod extends StatelessWidget {
  const _DealsPeriod({
    required this.events,
    required this.first,
    required this.last,
  });

  final List<LeadCalendarEvent> events;
  final DateTime first;
  final DateTime last;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    final inSpan = [
      for (final e in events)
        if (_dayOf(e) case final d? when !d.isBefore(first) && !d.isAfter(last))
          e,
    ];
    final actions = inSpan.where((e) => e.type == 'activity').length;
    final closes = inSpan.where((e) => e.type == 'close').length;
    final late = inSpan.where((e) => e.isOverdue).length;
    Widget stat(String label, int value, {Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            '$value',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Próximas acciones y cierres estimados de las oportunidades abiertas.',
          style: TextStyle(fontSize: 11, color: muted),
        ),
        const SizedBox(height: 6),
        stat('Acciones agendadas', actions),
        stat('Cierres estimados', closes),
        stat(
          'Vencidos',
          late,
          color: late > 0
              ? NereusTokens.status(context, NereusTokens.danger)
              : null,
        ),
      ],
    );
  }
}

/// Calendario del Pipeline: acciones agendadas y cierres estimados.
class PipelineCalendarView extends StatelessWidget {
  const PipelineCalendarView({
    super.key,
    required this.items,
    required this.onOpen,
  });

  final List<OpportunityItem> items;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) =>
      _CalendarView(onOpenLead: onOpen, localEvents: dealCalendarEvents(items));
}
