import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_calendar.dart';
import 'package:nereus_app/features/crm/domain/lead_effort.dart';

LeadItem _lead(Map<String, Object?> extra) => LeadItem.fromJson({
  'id': 'l1',
  'status': 'NEW',
  ...extra,
});

LeadCalendarEvent _event({
  required String id,
  required String type,
  required String leadId,
  String leadName = 'Ana',
  bool done = false,
}) => LeadCalendarEvent.fromJson({
  'id': id,
  'type': type,
  'date': '2026-12-10',
  'lead_id': leadId,
  'lead_name': leadName,
  'done': done,
});

void main() {
  group('leadDatesLine', () {
    test('muestra Creado en dd-mm-aaaa con la fecha local', () {
      final lead = _lead({'created': '2026-12-01T10:00:00-03:00'});
      expect(leadDatesLine(lead), 'Creado 01-12-2026');
    });

    test('sin createdAt no muestra nada', () {
      expect(leadDatesLine(_lead({})), isNull);
    });

    test('agrega Vence cuando el requerimiento tiene fecha futura', () {
      final lead = _lead({
        'created': '2026-12-01T10:00:00-03:00',
        'requirement_outcome': 'with_requirement',
        'requirement_due_date': '2099-01-20',
      });
      expect(leadDatesLine(lead), 'Creado 01-12-2026 · Vence 20-01-2099');
    });

    test('marca Vencida cuando la fecha ya pasó y sigue abierto', () {
      final lead = _lead({
        'created': '2026-12-01T10:00:00-03:00',
        'requirement_outcome': 'with_requirement',
        'requirement_due_date': '2026-12-05',
      });
      expect(
        leadDatesLine(lead, now: DateTime(2026, 12, 15)),
        'Creado 01-12-2026 · Vencida 05-12-2026',
      );
    });
  });

  group('effortColumns', () {
    test('agrupa por empresa, cuenta acciones y ordena por esfuerzo', () {
      final leads = [
        _lead({'id': 'a', 'company': 'Agro SpA'}),
        _lead({'id': 'b', 'company': ''}),
        _lead({'id': 'c', 'company': 'Agro SpA'}),
      ];
      final events = [
        _event(id: '1', type: 'requirement', leadId: 'a'),
        _event(id: '2', type: 'contact', leadId: 'c'),
        _event(id: '3', type: 'activity', leadId: 'a', done: true),
        _event(id: '4', type: 'activity', leadId: 'a'),
        _event(id: '5', type: 'contact', leadId: 'b', leadName: 'Pedro'),
        _event(id: '6', type: 'survey', leadId: 'b'),
      ];

      final most = effortColumns(events: events, leads: leads);
      expect(most.map((c) => c.label), ['Agro SpA', 'Pedro']);
      expect(most.first.effort, 3);
      expect(most.last.effort, 1);

      final least = effortColumns(events: events, leads: leads, most: false);
      expect(least.map((c) => c.label), ['Pedro', 'Agro SpA']);
    });

    test('el detalle lista exactamente las acciones que se cuentan', () {
      final leads = [
        _lead({'id': 'a', 'company': 'Agro SpA'}),
      ];
      final events = [
        _event(id: '1', type: 'requirement', leadId: 'a'),
        _event(id: '2', type: 'contact', leadId: 'a'),
        _event(id: '3', type: 'activity', leadId: 'a', done: true),
        _event(id: '4', type: 'activity', leadId: 'a'), // pendiente: no cuenta
        _event(id: '5', type: 'survey', leadId: 'a'), // encuesta: no cuenta
      ];
      final column = effortColumns(events: events, leads: leads).single;
      expect(column.effort, 3);
      expect(column.actions.map((e) => e.id), ['1', '2', '3']);
      expect(column.countOf('requirement'), 1);
      expect(column.countOf('contact'), 1);
      expect(column.countOf('activity'), 1);
    });

    test('sin eventos no hay columnas', () {
      expect(effortColumns(events: const [], leads: const []), isEmpty);
    });
  });
}
