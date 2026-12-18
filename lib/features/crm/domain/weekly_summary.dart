import 'package:flutter/foundation.dart';

/// Resumen de GET /api/crm/leads/weekly_summary/?days=N.
/// Las cifras pueden venir nulas; la UI muestra un guion.
@immutable
class WeeklySummary {
  const WeeklySummary({
    this.days = 7,
    this.contacts,
    this.newLeads,
    this.openRequirements,
    this.overdue,
    this.converted,
    this.lost,
    this.contactedWithin48hPct,
    this.avgDaysToFirstContact,
    this.conversionRatePct,
  });

  final int days;
  final int? contacts;
  final int? newLeads;
  final int? openRequirements;
  final int? overdue;
  final int? converted;
  final int? lost;

  /// Porcentaje 0-100 de prospectos contactados dentro de 48 h.
  final double? contactedWithin48hPct;
  final double? avgDaysToFirstContact;

  /// Porcentaje 0-100.
  final double? conversionRatePct;

  /// Contrato real de `GET /api/crm/leads/weekly_summary/?days=N`.
  factory WeeklySummary.fromJson(Map<String, dynamic> json, {int days = 7}) {
    return WeeklySummary(
      days: _int(json['period_days']) ?? days,
      contacts: _int(json['contacts_count']),
      newLeads: _int(json['new_leads_count']),
      openRequirements: _int(json['requirements_open_count']),
      overdue: _int(json['overdue_count']),
      converted: _int(json['converted_count']),
      lost: _int(json['lost_count']),
      contactedWithin48hPct: _double(json['first_contact_within_48h_pct']),
      avgDaysToFirstContact: _double(json['avg_days_to_first_contact']),
      conversionRatePct: _double(json['conversion_rate_pct']),
    );
  }

  static int? _int(Object? value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static double? _double(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }
}
