import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_filter.dart';

LeadItem lead(String id, {String status = 'NEW', String priority = 'NORMAL'}) =>
    LeadItem(id: id, firstName: id, status: status, priority: priority);

void main() {
  final leads = [
    lead('a'),
    lead('b', status: 'CONTACTED', priority: 'HIGH'),
    lead('c', status: 'CONVERTED'),
    lead('d', status: 'LOST', priority: 'URGENT'),
    lead('e', status: 'ARCHIVED'),
  ];
  List<String> ids(LeadFilter f, {required bool kanban}) => [
    for (final l in leads)
      if (f.matches(l, kanban: kanban)) l.id,
  ];

  test('lista sin filtro oculta cerrados; kanban muestra todo', () {
    expect(ids(LeadFilter.none, kanban: false), ['a', 'b']);
    expect(ids(LeadFilter.none, kanban: true), ['a', 'b', 'c', 'd', 'e']);
  });

  test('estado elegido en lista incluye ese estado aunque sea cerrado', () {
    expect(
      ids(const LeadFilter(statuses: {'CONVERTED'}), kanban: false),
      ['c'],
    );
    // ARCHIVED cuenta como Perdido.
    expect(ids(const LeadFilter(statuses: {'LOST'}), kanban: false), [
      'd',
      'e',
    ]);
  });

  test('en kanban el estado se ignora y la prioridad aplica', () {
    const f = LeadFilter(statuses: {'NEW'}, priorities: {'URGENT', 'HIGH'});
    expect(ids(f, kanban: true), ['b', 'd']);
    expect(f.activeCount(kanban: true), 2);
    expect(f.activeCount(kanban: false), 3);
  });

  test('incluir cerrados en lista', () {
    expect(
      ids(const LeadFilter(includeClosed: true), kanban: false).length,
      5,
    );
  });

  test('igualdad por valor y toggled', () {
    expect(
      const LeadFilter(priorities: {'LOW'}),
      const LeadFilter(priorities: {'LOW'}),
    );
    expect(LeadFilter.toggled({'a'}, 'a'), isEmpty);
    expect(LeadFilter.toggled({'a'}, 'b'), {'a', 'b'});
  });
}
