import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Formato único de fechas, horas y montos para toda la app.
///
/// - Fechas: `dd-mm-aaaa`. Horas: `HH:mm`, siempre en America/Santiago.
/// - Pesos chilenos sin decimales y con punto de miles.
abstract final class NereusFormat {
  static const placeholder = '—';

  static tz.Location? _santiago;

  static tz.Location get _zone {
    final cached = _santiago;
    if (cached != null) return cached;
    tzdata.initializeTimeZones();
    return _santiago = tz.getLocation('America/Santiago');
  }

  static final _dateOnly = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  static final _embedded = RegExp(
    r'\d{4}-\d{2}-\d{2}(?:[T ]\d{2}:\d{2}(?::\d{2}(?:\.\d+)?)?'
    r'(?:Z|[+-]\d{2}:?\d{2})?)?',
  );

  /// `dd-mm-aaaa`, o [empty] si no hay fecha.
  static String date(Object? value, {String empty = placeholder}) {
    final parsed = _parse(value);
    if (parsed == null) return _fallback(value, empty);
    return _dmy(parsed.wall);
  }

  /// Día de calendario de un [DateTime] elegido por la persona (sin cambio de zona).
  static String dateOf(DateTime day) => _dmy(day);

  /// Día de calendario (Santiago) de una fecha/hora del API, sin hora.
  static DateTime? calendarDay(Object? value) {
    final parsed = _parse(value);
    if (parsed == null) return null;
    return DateTime(parsed.wall.year, parsed.wall.month, parsed.wall.day);
  }

  /// `dd-mm-aaaa HH:mm` (solo la fecha si el dato no trae hora).
  static String dateTime(Object? value, {String empty = placeholder}) {
    final parsed = _parse(value);
    if (parsed == null) return _fallback(value, empty);
    final day = _dmy(parsed.wall);
    return parsed.hasTime ? '$day ${_hm(parsed.wall)}' : day;
  }

  /// `HH:mm` en hora de Santiago.
  static String time(Object? value, {String empty = placeholder}) {
    final parsed = _parse(value);
    if (parsed == null || !parsed.hasTime) return empty;
    return _hm(parsed.wall);
  }

  /// Reemplaza las fechas ISO que vengan dentro de un texto libre.
  static String embedded(String text) =>
      text.replaceAllMapped(_embedded, (m) => dateTime(m[0]));

  /// Pesos chilenos: `$1.234.567`, sin decimales.
  static String clp(num value) {
    final rounded = value.round();
    final digits = rounded.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return '${rounded < 0 ? '-' : ''}\$$buffer';
  }

  static String _fallback(Object? value, String empty) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? empty : text;
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  static String _dmy(DateTime d) =>
      '${_two(d.day)}-${_two(d.month)}-${d.year.toString().padLeft(4, '0')}';

  static String _hm(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';

  static ({DateTime wall, bool hasTime})? _parse(Object? value) {
    if (value is DateTime) return (wall: _toSantiago(value), hasTime: true);
    if (value is! String) return null;
    final text = value.trim();
    if (text.isEmpty) return null;
    if (_dateOnly.hasMatch(text)) {
      final d = DateTime.tryParse(text);
      return d == null ? null : (wall: d, hasTime: false);
    }
    final parsed = DateTime.tryParse(text);
    if (parsed == null) return null;
    // Con zona (Z o +hh:mm) Dart devuelve UTC; sin zona es hora de pared.
    return (wall: parsed.isUtc ? _toSantiago(parsed) : parsed, hasTime: true);
  }

  static DateTime _toSantiago(DateTime instant) {
    final local = tz.TZDateTime.from(instant.toUtc(), _zone);
    return DateTime(
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
      local.second,
    );
  }
}
