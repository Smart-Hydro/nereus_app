import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_pending.dart';
import 'package:nereus_app/features/crm/domain/lead_priority.dart';

void main() {
  test('parsea una fila de my_pending', () {
    final item = LeadPendingItem.fromJson(const {
      'id': '7',
      'full_name': 'Roberto Henríquez',
      'company': 'Agrícola Los Aromos',
      'priority': 'URGENT',
      'priority_display': 'Urgente',
      'requirement_text': 'Telemetría de 3 pozos',
      'requirement_due_date': '2026-12-10',
      'is_overdue': true,
      'requirement_assigned_to_name': 'Martín Soto',
      'last_contact_at': '2026-12-09T12:00:00Z',
    });

    expect(item.id, '7');
    expect(item.name, 'Roberto Henríquez');
    expect(item.priorityLevel, LeadPriority.urgent);
    expect(item.requirementDueDate, DateTime(2026, 12, 10));
    expect(item.isOverdue, isTrue);
    expect(item.lastContactAt, isNotNull);
  });

  test('prioridad desconocida o ausente cae en Normal', () {
    expect(LeadPriority.normalize(null), 'NORMAL');
    expect(LeadPriority.normalize('crítica'), 'NORMAL');
    expect(LeadPriority.normalize(' low '), 'LOW');
    final item = LeadPendingItem.fromJson(const {'id': '1'});
    expect(item.priorityLevel, LeadPriority.normal);
    expect(item.isOverdue, isFalse);
    expect(item.name, 'Prospecto');
  });

  test('LeadItem toma la prioridad del API y por defecto es Normal', () {
    expect(
      LeadItem.fromJson(const {'id': 1, 'priority': 'HIGH'}).priority,
      'HIGH',
    );
    expect(LeadItem.fromJson(const {'id': 1}).priority, 'NORMAL');
  });
}
