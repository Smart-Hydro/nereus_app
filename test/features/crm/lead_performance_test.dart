import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/domain/lead_performance.dart';

void main() {
  test('parsea todos los campos del API', () {
    final perf = LeadPerformance.fromJson(const {
      'days_open': 12,
      'days_to_first_contact': 2,
      'contacts_count': 3,
      'requirements_with_count': 1,
      'activities_count': 5,
      'opportunities_count': 1,
      'stage': 'Prospección',
      'converted': true,
      'days_to_conversion': 9,
      'last_contact_at': '2026-12-12T15:30:00Z',
    });

    expect(perf.daysOpen, 12);
    expect(perf.daysToFirstContact, 2);
    expect(perf.contactsCount, 3);
    expect(perf.requirementsWithCount, 1);
    expect(perf.activitiesCount, 5);
    expect(perf.opportunitiesCount, 1);
    expect(perf.stage, 'Prospección');
    expect(perf.converted, isTrue);
    expect(perf.daysToConversion, 9);
    expect(perf.lastContactAt, DateTime.utc(2026, 12, 12, 15, 30));
  });

  test('todos los campos nulos quedan nulos, sin lanzar', () {
    final perf = LeadPerformance.fromJson(const {
      'days_open': null,
      'days_to_first_contact': null,
      'contacts_count': null,
      'stage': null,
      'converted': null,
      'last_contact_at': null,
    });

    expect(perf.daysOpen, isNull);
    expect(perf.daysToFirstContact, isNull);
    expect(perf.contactsCount, isNull);
    expect(perf.stage, isNull);
    expect(perf.converted, isNull);
    expect(perf.lastContactAt, isNull);
  });

  test('acepta números y booleanos como texto', () {
    final perf = LeadPerformance.fromJson(const {
      'days_open': '7',
      'activities_count': 4.0,
      'converted': 'false',
    });

    expect(perf.daysOpen, 7);
    expect(perf.activitiesCount, 4);
    expect(perf.converted, isFalse);
  });

  test('un JSON vacío no rompe el modelo', () {
    final perf = LeadPerformance.fromJson(const {});
    expect(perf.daysOpen, isNull);
    expect(perf.lastContactAt, isNull);
  });
}
