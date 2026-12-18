import 'package:flutter/foundation.dart';
import 'package:nereus_app/core/json_util.dart';

/// Medición de tiempo y esfuerzo de un prospecto (sin costo monetario).
/// Todos los campos pueden venir nulos desde el API.
@immutable
class LeadPerformance {
  const LeadPerformance({
    this.daysOpen,
    this.daysToFirstContact,
    this.contactsCount,
    this.requirementsWithCount,
    this.activitiesCount,
    this.opportunitiesCount,
    this.stage,
    this.converted,
    this.daysToConversion,
    this.lastContactAt,
  });

  final int? daysOpen;
  final int? daysToFirstContact;
  final int? contactsCount;
  final int? requirementsWithCount;
  final int? activitiesCount;
  final int? opportunitiesCount;
  final String? stage;
  final bool? converted;
  final int? daysToConversion;
  final DateTime? lastContactAt;

  factory LeadPerformance.fromJson(Map<String, dynamic> json) {
    return LeadPerformance(
      daysOpen: _intOrNull(json['days_open']),
      daysToFirstContact: _intOrNull(json['days_to_first_contact']),
      contactsCount: _intOrNull(json['contacts_count']),
      requirementsWithCount: _intOrNull(json['requirements_with_count']),
      activitiesCount: _intOrNull(json['activities_count']),
      opportunitiesCount: _intOrNull(json['opportunities_count']),
      stage: asStringOrNull(json['stage']),
      converted: _boolOrNull(json['converted']),
      daysToConversion: _intOrNull(json['days_to_conversion']),
      lastContactAt: DateTime.tryParse(asString(json['last_contact_at'])),
    );
  }

  static int? _intOrNull(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static bool? _boolOrNull(Object? value) {
    if (value is bool) return value;
    if (value is String) {
      final v = value.trim().toLowerCase();
      if (v == 'true') return true;
      if (v == 'false') return false;
    }
    return null;
  }
}
