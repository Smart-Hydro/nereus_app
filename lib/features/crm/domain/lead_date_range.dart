import 'package:flutter/foundation.dart';
import 'package:nereus_app/core/format/nereus_format.dart';

/// Presets del filtro de fecha de creación del prospecto.
enum LeadDatePreset {
  today('Hoy', 0),
  last7('7 días', 6),
  last30('30 días', 29),
  all('Todo', -1);

  const LeadDatePreset(this.label, this.backDays);

  final String label;

  /// Días hacia atrás desde hoy (incluido). -1 = sin rango.
  final int backDays;
}

/// Rango de creación del prospecto por día de calendario (Santiago).
/// Ambos extremos son inclusivos. Sin extremos = sin filtro.
@immutable
class LeadDateRange {
  const LeadDateRange({this.from, this.to});

  static const all = LeadDateRange();

  /// Solo día (hora 00:00). Nulos = sin límite.
  final DateTime? from;
  final DateTime? to;

  bool get isAll => from == null && to == null;

  /// Parámetros de GET /api/crm/leads/ (`YYYY-MM-DD`).
  String? get createdFromParam => from == null ? null : isoDay(from!);
  String? get createdToParam => to == null ? null : isoDay(to!);

  /// Rango de un preset tomando [today] como último día.
  factory LeadDateRange.preset(LeadDatePreset preset, DateTime today) {
    if (preset.backDays < 0) return all;
    final end = DateTime(today.year, today.month, today.day);
    return LeadDateRange(
      from: end.subtract(Duration(days: preset.backDays)),
      to: end,
    );
  }

  /// Un prospecto sin fecha conocida se mantiene (no se puede descartar).
  bool contains(DateTime? created) {
    if (isAll) return true;
    final day = NereusFormat.calendarDay(created);
    if (day == null) return true;
    if (from != null && day.isBefore(from!)) return false;
    if (to != null && day.isAfter(to!)) return false;
    return true;
  }

  /// Texto corto para el chip del rango, en español de Chile.
  String get label {
    if (isAll) return 'Todas las fechas';
    final f = from == null ? '…' : NereusFormat.dateOf(from!);
    final t = to == null ? '…' : NereusFormat.dateOf(to!);
    return '$f – $t';
  }

  /// Preset que coincide exactamente con el rango, o null si es personalizado.
  LeadDatePreset? matchingPreset(DateTime today) {
    for (final preset in LeadDatePreset.values) {
      if (LeadDateRange.preset(preset, today) == this) return preset;
    }
    return null;
  }

  /// `YYYY-MM-DD` para la query del API.
  static String isoDay(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  @override
  bool operator ==(Object other) =>
      other is LeadDateRange && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);
}
