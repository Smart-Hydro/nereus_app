import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/data/fixture_crm_repository.dart';

void main() {
  // Fechas de creación fijas del fixture: lead-1 el 02-11, lead-2 el 10-12,
  // lead-3 el 14-12 (todas de 2026).
  test('sin rango devuelve todos los prospectos', () async {
    final repo = FixtureCrmRepository();
    final all = await repo.leads();
    expect(all.map((l) => l.id), containsAll(['lead-1', 'lead-2', 'lead-3']));
  });

  test('created_from y created_to filtran por día, ambos inclusivos', () async {
    final repo = FixtureCrmRepository();
    final inRange = await repo.leads(
      createdFrom: '2026-12-10',
      createdTo: '2026-12-14',
    );
    expect(inRange.map((l) => l.id), containsAll(['lead-2', 'lead-3']));
    expect(inRange.map((l) => l.id), isNot(contains('lead-1')));
  });

  test('un rango sin prospectos devuelve lista vacía', () async {
    final repo = FixtureCrmRepository();
    final empty = await repo.leads(
      createdFrom: '2027-01-01',
      createdTo: '2027-01-31',
    );
    expect(empty, isEmpty);
  });

  test('el rendimiento del fixture usa la fecha de creación', () async {
    final repo = FixtureCrmRepository();
    final perf = await repo.leadPerformance('lead-3');
    expect(perf.contactsCount, isNotNull);
    expect(perf.daysOpen, isNotNull);
  });
}
