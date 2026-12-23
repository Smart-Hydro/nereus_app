import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/motion.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/lead_calendar.dart';
import 'package:nereus_app/features/crm/presentation/calendar/calendar_helpers.dart';
import 'package:nereus_app/features/crm/presentation/kpi_widgets.dart';

const calendarWeekdayLabels = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

/// Celdas de un mes desde el lunes previo al día 1, en [rows] filas.
List<DateTime> calendarMonthCells(DateTime month, int rows) {
  final start = calendarMonday(DateTime(month.year, month.month));
  return [
    for (var i = 0; i < rows * 7; i++)
      DateTime(start.year, start.month, start.day + i),
  ];
}

/// Filas de semana (lunes a domingo) que ocupa el mes.
int calendarMonthRows(DateTime month) {
  final blanks = DateTime(month.year, month.month).weekday - 1;
  final count = DateTime(month.year, month.month + 1, 0).day;
  return ((blanks + count) / 7).ceil();
}

/// Cuadrícula de un mes. Las celdas anchas muestran los títulos; las angostas
/// (teléfono) solo puntos de color.
class CalendarMonthGrid extends StatelessWidget {
  const CalendarMonthGrid({
    super.key,
    required this.month,
    required this.selected,
    required this.events,
    required this.onSelect,
    this.cellHeight,
  });

  final DateTime month;
  final DateTime selected;
  final List<LeadCalendarEvent> events;
  final ValueChanged<DateTime> onSelect;

  /// Alto de cada fila; si es null se calcula según el ancho.
  final double? cellHeight;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    final rows = calendarMonthRows(month);
    final days = calendarMonthCells(month, rows);
    final today = calendarToday();
    return LayoutBuilder(
      builder: (context, box) {
        final cellW = box.maxWidth / 7;
        final h = cellHeight ?? (cellW >= 84 ? 92.0 : 46.0);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 24,
              child: Row(
                children: [
                  for (final l in calendarWeekdayLabels)
                    Expanded(
                      child: Center(
                        child: Text(
                          l,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: muted,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            for (var row = 0; row < days.length; row += 7)
              Row(
                children: [
                  for (final day in days.sublist(row, row + 7))
                    Expanded(
                      child: SizedBox(
                        height: h,
                        child: CalendarDayCell(
                          day: day,
                          inMonth: day.month == month.month,
                          isToday: sameCalendarDay(day, today),
                          isSelected: sameCalendarDay(day, selected),
                          events: calendarEventsOn(events, day),
                          onTap: () => onSelect(day),
                        ),
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

/// Un día del mes: número, y debajo puntos o títulos según el espacio.
class CalendarDayCell extends StatelessWidget {
  const CalendarDayCell({
    super.key,
    required this.day,
    required this.inMonth,
    required this.isToday,
    required this.isSelected,
    required this.events,
    required this.onTap,
  });

  final DateTime day;
  final bool inMonth;
  final bool isToday;
  final bool isSelected;
  final List<LeadCalendarEvent> events;
  final VoidCallback onTap;

  static const _pillHeight = 18.0;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final roomy = box.maxHeight >= 72 && box.maxWidth >= 76;
        final pills = roomy
            ? ((box.maxHeight - 36) / (_pillHeight + 2)).floor().clamp(0, 3)
            : 0;
        final shown = events.take(roomy ? pills : 3).toList();
        final extra = events.length - shown.length;
        return Padding(
          padding: const EdgeInsets.all(2),
          child: AnimatedContainer(
            duration: Motion.of(context, Motion.fast),
            curve: Motion.fastCurve,
            decoration: BoxDecoration(
              color: isSelected
                  ? NereusTokens.hydroBlue.withValues(alpha: 0.10)
                  : null,
              border: Border.all(
                color: isSelected
                    ? NereusTokens.hydroBlue.withValues(alpha: 0.55)
                    : Colors.transparent,
              ),
              borderRadius: BorderRadius.circular(NereusTokens.radiusMd),
            ),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(NereusTokens.radiusMd),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 3, 4, 2),
                child: Column(
                  crossAxisAlignment: roomy
                      ? CrossAxisAlignment.stretch
                      : CrossAxisAlignment.center,
                  children: [
                    Align(
                      alignment: roomy
                          ? Alignment.centerLeft
                          : Alignment.center,
                      child: Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isToday ? NereusTokens.navy : null,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '${day.day}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isToday || isSelected
                                ? FontWeight.w700
                                : FontWeight.w400,
                            color: isToday
                                ? scheme.onPrimary
                                : inMonth
                                ? null
                                : muted.withValues(alpha: 0.5),
                          ),
                        ),
                      ),
                    ),
                    if (roomy) ...[
                      for (final e in shown) _Pill(event: e),
                      if (extra > 0)
                        Text(
                          '+$extra más',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 10, color: muted),
                        ),
                    ] else if (shown.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (final e in shown)
                            Container(
                              width: 5,
                              height: 5,
                              margin: const EdgeInsets.symmetric(horizontal: 1),
                              decoration: BoxDecoration(
                                color: calendarEventTone(e),
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.event});

  final LeadCalendarEvent event;

  @override
  Widget build(BuildContext context) {
    final tone = calendarEventTone(event);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Container(
        height: CalendarDayCell._pillHeight,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: tone.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          event.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: NereusTokens.readable(context, tone),
          ),
        ),
      ),
    );
  }
}
