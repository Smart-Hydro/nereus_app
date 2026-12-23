import 'package:flutter/material.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/lead_calendar.dart';
import 'package:nereus_app/features/google/google_calendar.dart';

/// Vistas del calendario.
enum CalendarScope {
  day('Día'),
  week('Semana'),
  month('Mes'),
  agenda('Agenda');

  const CalendarScope(this.label);
  final String label;
}

/// Días que cubre la vista Agenda desde el día seleccionado.
const calendarAgendaDays = 30;

const _monthNames = [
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

const _weekdayNames = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// «Enero 2027».
String calendarMonthLabel(DateTime d) =>
    '${_cap(_monthNames[d.month - 1])} ${d.year}';

/// «Lunes 4 de enero».
String calendarDayLabel(DateTime d) =>
    '${_cap(_weekdayNames[d.weekday - 1])} ${d.day} de '
    '${_monthNames[d.month - 1]}';

/// «Lun».
String calendarWeekdayShort(DateTime d) =>
    _cap(_weekdayNames[d.weekday - 1].substring(0, 3));

/// «4 ene».
String calendarShortDate(DateTime d) =>
    '${d.day} ${_monthNames[d.month - 1].substring(0, 3)}';

DateTime calendarToday() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

bool sameCalendarDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Día de calendario del evento (sin hora), o null si no tiene fecha.
DateTime? calendarDayOf(LeadCalendarEvent e) {
  final base = e.date ?? e.datetime?.toLocal();
  if (base == null) return null;
  return DateTime(base.year, base.month, base.day);
}

/// Lunes de la semana de [day].
DateTime calendarMonday(DateTime day) =>
    DateTime(day.year, day.month, day.day - (day.weekday - 1));

/// Primer y último día que cubre [scope] alrededor de [selected]. Con
/// [twoMonths] el mes se extiende al siguiente (máximo 62 días para el API).
(DateTime, DateTime) calendarSpan(
  CalendarScope scope,
  DateTime selected, {
  bool twoMonths = false,
}) {
  switch (scope) {
    case CalendarScope.day:
      return (selected, selected);
    case CalendarScope.week:
      final monday = calendarMonday(selected);
      return (monday, monday.add(const Duration(days: 6)));
    case CalendarScope.agenda:
      return (
        selected,
        DateTime(
          selected.year,
          selected.month,
          selected.day + calendarAgendaDays - 1,
        ),
      );
    case CalendarScope.month:
      return (
        DateTime(selected.year, selected.month),
        DateTime(selected.year, selected.month + (twoMonths ? 2 : 1), 0),
      );
  }
}

/// Avanza o retrocede [delta] períodos de [scope].
DateTime calendarShift(CalendarScope scope, DateTime from, int delta) =>
    switch (scope) {
      CalendarScope.day => DateTime(from.year, from.month, from.day + delta),
      CalendarScope.week => DateTime(
        from.year,
        from.month,
        from.day + 7 * delta,
      ),
      CalendarScope.agenda => DateTime(
        from.year,
        from.month,
        from.day + calendarAgendaDays * delta,
      ),
      CalendarScope.month => DateTime(from.year, from.month + delta, 1),
    };

/// Título del período visible.
String calendarPeriodLabel(CalendarScope scope, DateTime selected) {
  final (first, last) = calendarSpan(scope, selected);
  return switch (scope) {
    CalendarScope.day => calendarDayLabel(selected),
    CalendarScope.month => calendarMonthLabel(selected),
    _ =>
      '${calendarShortDate(first)} – ${calendarShortDate(last)} '
          '${last.year}',
  };
}

/// Color del evento según su tipo (los de Google traen el suyo).
Color calendarEventTone(LeadCalendarEvent e) {
  if (e.type == 'google') return parseCalendarColor(e.colorHex ?? '');
  if (e.isOverdue && !e.done) return NereusTokens.danger;
  return switch (e.type) {
    'requirement' => NereusTokens.amber,
    'survey' || 'close' => NereusTokens.emerald,
    'contact' => NereusTokens.hydroBlue,
    _ => NereusTokens.inkMuted,
  };
}

String calendarTypeLabel(String type) => switch (type) {
  'contact' => 'Contacto',
  'requirement' => 'Acción',
  'survey' => 'Levantamiento',
  'close' => 'Cierre estimado',
  'google' => 'Google',
  _ => 'Actividad',
};

/// Eventos de [events] que caen en [day], los con hora primero y por hora.
List<LeadCalendarEvent> calendarEventsOn(
  List<LeadCalendarEvent> events,
  DateTime day,
) {
  final rows = [
    for (final e in events)
      if (calendarDayOf(e) case final d? when sameCalendarDay(d, day)) e,
  ];
  rows.sort((a, b) {
    final ta = a.datetime;
    final tb = b.datetime;
    if (ta == null && tb == null) return 0;
    if (ta == null) return -1;
    if (tb == null) return 1;
    return ta.compareTo(tb);
  });
  return rows;
}

/// El API avisó que el usuario no tiene Google conectado.
bool isGoogleNotConnected(Object? error) =>
    error is ApiError &&
    (error.code == 'google_not_connected' ||
        error.message.contains('google_not_connected'));

/// Google no está habilitado en este entorno.
bool isGoogleNotConfigured(Object? error) =>
    error is ApiError && error.code == 'google_not_configured';
