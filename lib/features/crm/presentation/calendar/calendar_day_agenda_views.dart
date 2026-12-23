import 'package:flutter/material.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/lead_calendar.dart';
import 'package:nereus_app/features/crm/presentation/calendar/calendar_event_tile.dart';
import 'package:nereus_app/features/crm/presentation/calendar/calendar_helpers.dart';
import 'package:nereus_app/features/crm/presentation/calendar/calendar_states.dart';
import 'package:nereus_app/features/crm/presentation/kpi_widgets.dart';

/// Vista Día: línea de tiempo con la hora a la izquierda.
class CalendarDayView extends StatelessWidget {
  const CalendarDayView({
    super.key,
    required this.day,
    required this.events,
    required this.onOpenLead,
  });

  final DateTime day;
  final List<LeadCalendarEvent> events;
  final ValueChanged<String> onOpenLead;

  @override
  Widget build(BuildContext context) {
    final rows = calendarEventsOn(events, day);
    if (rows.isEmpty) {
      return const CalendarEmpty(message: 'Sin eventos este día.');
    }
    final muted = inkOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final e in rows)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 52,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    e.datetime == null
                        ? 'Todo el día'
                        : NereusFormat.time(e.datetime),
                    maxLines: 2,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: muted,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: CalendarEventTile(
                  event: e,
                  onOpenLead: onOpenLead,
                  showTime: false,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// Encabezado de un día dentro de las vistas Semana y Agenda.
class CalendarDayHeader extends StatelessWidget {
  const CalendarDayHeader({
    super.key,
    required this.day,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final DateTime day;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    final today = sameCalendarDay(day, calendarToday());
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(NereusTokens.radiusSm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Row(
          children: [
            Flexible(
              child: Text(
                calendarDayLabel(day),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? NereusTokens.hydroBlue : null,
                ),
              ),
            ),
            if (today) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: NereusTokens.navy,
                  borderRadius: BorderRadius.circular(NereusTokens.radiusPill),
                ),
                child: Text(
                  'Hoy',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onPrimary,
                  ),
                ),
              ),
            ],
            const Spacer(),
            if (count > 0)
              Text(
                count == 1 ? '1 evento' : '$count eventos',
                style: TextStyle(fontSize: 11, color: muted),
              ),
          ],
        ),
      ),
    );
  }
}

/// Vista Semana: una tarjeta por día, de lunes a domingo.
class CalendarWeekView extends StatelessWidget {
  const CalendarWeekView({
    super.key,
    required this.first,
    required this.selected,
    required this.events,
    required this.onSelect,
    required this.onOpenLead,
  });

  final DateTime first;
  final DateTime selected;
  final List<LeadCalendarEvent> events;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<String> onOpenLead;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < 7; i++)
          _DayCard(
            day: DateTime(first.year, first.month, first.day + i),
            selected: sameCalendarDay(
              DateTime(first.year, first.month, first.day + i),
              selected,
            ),
            events: events,
            onSelect: onSelect,
            onOpenLead: onOpenLead,
            emptyText: 'Sin eventos',
          ),
      ],
    );
  }
}

/// Vista Agenda: los próximos días con eventos, agrupados por día.
class CalendarAgendaList extends StatelessWidget {
  const CalendarAgendaList({
    super.key,
    required this.first,
    required this.selected,
    required this.events,
    required this.onSelect,
    required this.onOpenLead,
  });

  final DateTime first;
  final DateTime selected;
  final List<LeadCalendarEvent> events;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<String> onOpenLead;

  @override
  Widget build(BuildContext context) {
    final days = [
      for (var i = 0; i < calendarAgendaDays; i++)
        DateTime(first.year, first.month, first.day + i),
    ];
    final withEvents = [
      for (final d in days)
        if (calendarEventsOn(events, d).isNotEmpty) d,
    ];
    if (withEvents.isEmpty) {
      return const CalendarEmpty(
        message: 'No hay eventos en los próximos 30 días.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final d in withEvents)
          _DayCard(
            day: d,
            selected: sameCalendarDay(d, selected),
            events: events,
            onSelect: onSelect,
            onOpenLead: onOpenLead,
            emptyText: '',
          ),
      ],
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.day,
    required this.selected,
    required this.events,
    required this.onSelect,
    required this.onOpenLead,
    required this.emptyText,
  });

  final DateTime day;
  final bool selected;
  final List<LeadCalendarEvent> events;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<String> onOpenLead;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final rows = calendarEventsOn(events, day);
    final muted = inkOf(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(NereusTokens.radiusMd),
          border: Border.all(
            color: selected
                ? NereusTokens.hydroBlue.withValues(alpha: 0.6)
                : (dark ? NereusTokens.darkLine : NereusTokens.line),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CalendarDayHeader(
              day: day,
              count: rows.length,
              selected: selected,
              onTap: () => onSelect(day),
            ),
            if (rows.isEmpty && emptyText.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 2, bottom: 4),
                child: Text(
                  emptyText,
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ),
            for (final e in rows)
              CalendarEventTile(event: e, onOpenLead: onOpenLead),
          ],
        ),
      ),
    );
  }
}
