part of 'prospectos_screen.dart';

enum _CalendarScope { month, week }

/// Calendario de actividades: mes o semana, puntos por tipo, agenda del día.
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
  var _scope = _CalendarScope.month;
  var _showApp = true;
  late DateTime _selected = _today();

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  /// Primer y último día visibles (máximo 62 días para el API). Dos meses
  /// seguidos nunca pasan de 62 días, así que basta un solo pedido.
  (DateTime, DateTime) _spanFor({required bool twoMonths}) {
    if (_scope == _CalendarScope.week) {
      final monday = _selected.subtract(Duration(days: _selected.weekday - 1));
      return (monday, monday.add(const Duration(days: 6)));
    }
    return (
      DateTime(_selected.year, _selected.month),
      DateTime(_selected.year, _selected.month + (twoMonths ? 2 : 1), 0),
    );
  }

  void _move(int delta) {
    setState(() {
      _selected = _scope == _CalendarScope.week
          ? _selected.add(Duration(days: 7 * delta))
          : DateTime(_selected.year, _selected.month + delta, _selected.day);
    });
  }

  @override
  Widget build(BuildContext context) {
    final wide =
        MediaQuery.sizeOf(context).width >= CalendarPanels.wideBreakpoint;
    final twoMonths = wide && _scope == _CalendarScope.month;
    final (first, last) = _spanFor(twoMonths: twoMonths);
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
    final grid = twoMonths
        ? _TwoMonthsGrid(
            first: DateTime(_selected.year, _selected.month),
            selected: _selected,
            events: all,
            onSelect: (day) => setState(() => _selected = day),
          )
        : _CalendarGrid(
            scope: _scope,
            focus: _selected,
            selected: _selected,
            events: all,
            onSelect: (day) => setState(() => _selected = day),
          );
    final filters = withGoogle
        ? GoogleCalendarBar(
            showApp: _showApp,
            onToggleApp: () => setState(() => _showApp = !_showApp),
          )
        : null;
    final header = _CalendarHeader(
      scope: _scope,
      label: _scope == _CalendarScope.week
          ? '${NereusFormat.dateOf(first)} – ${NereusFormat.dateOf(last)}'
          : _monthLabel(_selected),
      onScope: (s) => setState(() => _scope = s),
      onPrev: () => _move(-1),
      onNext: () => _move(1),
    );
    Widget gridBody() => AsyncBody(
      isLoading: events.isLoading && !events.hasValue,
      hasError: events.hasError && !events.hasValue,
      isEmpty: !events.hasValue,
      // El esqueleto es una lista: dentro de un scroll necesita altura fija.
      skeleton: const SizedBox(height: 300, child: ShimmerList()),
      errorMessage: userFacingErrorMessage(events.error ?? 'Error'),
      isNetworkError: isNetworkFailure(events.error ?? 'Error'),
      onRetry: () => ref.invalidate(calendarEventsProvider),
      child: grid,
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
        gridBody(),
      ],
    );
    final calendarFill = Column(
      mainAxisSize: MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        if (filters != null) ...[const SizedBox(height: 8), filters],
        const SizedBox(height: 8),
        Expanded(child: gridBody()),
      ],
    );
    return CalendarPanels(
      effortTitle: local != null ? 'Resumen' : 'Esfuerzo por cliente',
      calendar: calendar,
      calendarFill: wide ? calendarFill : null,
      agenda: _Agenda(
        day: _selected,
        events: [
          for (final e in all)
            if (_dayOf(e) == _selected) e,
        ],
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

  static String _monthLabel(DateTime d) {
    const names = [
      'enero',
      'febrero',
      'marzo',
      'abril',
      'mayo',
      'junio',
      'julio',
      'agosto',
      'septiembre',
      'octubre',
      'noviembre',
      'diciembre',
    ];
    return '${names[d.month - 1]} ${d.year}';
  }
}

DateTime? _dayOf(LeadCalendarEvent e) {
  final base = e.date ?? e.datetime?.toLocal();
  if (base == null) return null;
  return DateTime(base.year, base.month, base.day);
}

Color _eventTone(LeadCalendarEvent e) {
  if (e.type == 'google') return parseCalendarColor(e.colorHex ?? '');
  if (e.isOverdue && !e.done) return NereusTokens.danger;
  return switch (e.type) {
    'requirement' => NereusTokens.amber,
    'survey' || 'close' => NereusTokens.emerald,
    'contact' => NereusTokens.hydroBlue,
    _ => NereusTokens.inkMuted,
  };
}

class _CalendarHeader extends StatelessWidget {
  const _CalendarHeader({
    required this.scope,
    required this.label,
    required this.onScope,
    required this.onPrev,
    required this.onNext,
  });

  final _CalendarScope scope;
  final String label;
  final ValueChanged<_CalendarScope> onScope;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedButton<_CalendarScope>(
          segments: const [
            ButtonSegment(value: _CalendarScope.month, label: Text('Mes')),
            ButtonSegment(value: _CalendarScope.week, label: Text('Semana')),
          ],
          selected: {scope},
          onSelectionChanged: (v) => onScope(v.first),
        ),
        IconButton(
          tooltip: 'Anterior',
          onPressed: onPrev,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Text(label, style: Theme.of(context).textTheme.titleSmall),
        IconButton(
          tooltip: 'Siguiente',
          onPressed: onNext,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }
}

/// Cuadrícula del mes o de la semana, con puntos por evento.
class _CalendarGrid extends StatelessWidget {
  const _CalendarGrid({
    required this.scope,
    required this.focus,
    required this.selected,
    required this.events,
    required this.onSelect,
  });

  final _CalendarScope scope;
  final DateTime focus;
  final DateTime selected;
  final List<LeadCalendarEvent> events;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final days = <DateTime>[];
    if (scope == _CalendarScope.week) {
      final monday = focus.subtract(Duration(days: focus.weekday - 1));
      days.addAll([for (var i = 0; i < 7; i++) monday.add(Duration(days: i))]);
    } else {
      final first = DateTime(focus.year, focus.month);
      final blanks = first.weekday - 1;
      final count = DateTime(focus.year, focus.month + 1, 0).day;
      // Celdas vacías antes del día 1 para alinear con la semana.
      for (var i = 0; i < blanks; i++) {
        days.add(first.subtract(Duration(days: blanks - i)));
      }
      days.addAll([
        for (var d = 1; d <= count; d++) DateTime(focus.year, focus.month, d),
      ]);
      while (days.length % 7 != 0) {
        days.add(days.last.add(const Duration(days: 1)));
      }
    }
    final today = DateTime.now();
    const labels = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
    final muted = inkOf(context);
    return Column(
      children: [
        Row(
          children: [
            for (final l in labels)
              Expanded(
                child: Center(
                  child: Text(l, style: TextStyle(fontSize: 11, color: muted)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (var row = 0; row < days.length; row += 7)
          Row(
            children: [
              for (final day in days.sublist(row, row + 7))
                Expanded(
                  child: _DayCell(
                    day: day,
                    inMonth:
                        scope == _CalendarScope.week ||
                        day.month == focus.month,
                    isToday:
                        day.year == today.year &&
                        day.month == today.month &&
                        day.day == today.day,
                    isSelected: day == selected,
                    events: [
                      for (final e in events)
                        if (_dayOf(e) == day) e,
                    ],
                    onTap: () => onSelect(day),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.inMonth,
    required this.isToday,
    required this.isSelected,
    required this.events,
    required this.onTap,
    this.height = 46,
  });

  final double height;

  final DateTime day;
  final bool inMonth;
  final bool isToday;
  final bool isSelected;
  final List<LeadCalendarEvent> events;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: height,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: isSelected
              ? NereusTokens.hydroBlue.withValues(alpha: 0.10)
              : null,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${day.day}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
                color: inMonth ? null : muted.withValues(alpha: 0.5),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final e in events.take(3))
                  Container(
                    width: 5,
                    height: 5,
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(
                      color: _eventTone(e),
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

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
  Widget build(BuildContext context) => _CalendarView(
    onOpenLead: onOpen,
    localEvents: dealCalendarEvents(items),
  );
}
