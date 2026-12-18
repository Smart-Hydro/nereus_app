import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_board.dart';

void main() {
  final now = DateTime(2026, 12, 17, 12);

  test('cuenta vencidos y sin contacto', () {
    final stats = leadColumnStatsOf([
      LeadItem(
        id: '1',
        firstName: 'A',
        status: 'CONTACTED',
        requirementOutcome: 'with_requirement',
        openRequirements: 1,
        requirementDueDate: DateTime(2026, 12, 1),
        lastContactAt: DateTime(2026, 12, 16),
      ),
      LeadItem(
        id: '2',
        firstName: 'B',
        status: 'CONTACTED',
        lastContactAt: DateTime(2026, 12, 1),
      ),
      const LeadItem(id: '3', firstName: 'C', status: 'LOST'),
    ], now: now);
    expect(stats.overdue, 1);
    expect(stats.stale, 1);
    expect(stats.isEmpty, isFalse);
  });

  test('sin alertas queda vacío', () {
    expect(leadColumnStatsOf(const [], now: now).isEmpty, isTrue);
  });
}
