import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/domain/weekly_summary.dart';

void main() {
  test('parsea el contrato real de weekly_summary', () {
    final s = WeeklySummary.fromJson(const {
      'period_days': 30,
      'period_start': '2026-11-15',
      'contacts_count': 14,
      'new_leads_count': 5,
      'requirements_open_count': 3,
      'overdue_count': 1,
      'converted_count': 2,
      'lost_count': 0,
      'first_contact_within_48h_pct': 62.5,
      'avg_days_to_first_contact': 1.8,
      'conversion_rate_pct': 12,
    }, days: 7);

    expect(s.days, 30);
    expect(s.contacts, 14);
    expect(s.newLeads, 5);
    expect(s.openRequirements, 3);
    expect(s.overdue, 1);
    expect(s.converted, 2);
    expect(s.lost, 0);
    expect(s.contactedWithin48hPct, 62.5);
    expect(s.avgDaysToFirstContact, 1.8);
    expect(s.conversionRatePct, 12);
  });

  test('porcentajes nulos quedan nulos, sin lanzar', () {
    final s = WeeklySummary.fromJson(const {
      'contacts_count': 0,
      'first_contact_within_48h_pct': null,
      'conversion_rate_pct': null,
      'lost_count': 'x',
    });
    expect(s.days, 7);
    expect(s.contacts, 0);
    expect(s.contactedWithin48hPct, isNull);
    expect(s.conversionRatePct, isNull);
    expect(s.lost, isNull);
  });
}
