import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_next_step.dart';

LeadItem _lead({
  String status = 'CONTACTED',
  String? outcome,
  DateTime? due,
  bool hasOpportunity = false,
}) {
  return LeadItem(
    id: 'l1',
    firstName: 'Ana',
    status: status,
    requirementOutcome: outcome,
    requirementDueDate: due,
    hasOpportunity: hasOpportunity,
  );
}

void main() {
  final now = DateTime(2026, 12, 15);

  test('prospecto nuevo sin contacto sugiere el primer contacto', () {
    final step = leadNextStep(_lead(status: 'NEW'), now: now);
    expect(step.title, 'Haz el primer contacto');
    expect(step.urgent, isFalse);
  });

  test('requerimiento vencido es urgente', () {
    final step = leadNextStep(
      _lead(outcome: 'with_requirement', due: DateTime(2026, 12, 10)),
      now: now,
    );
    expect(step.urgent, isTrue);
    expect(step.title, 'Requerimiento vencido');
  });

  test('requerimiento vigente muestra la fecha con día/mes', () {
    final step = leadNextStep(
      _lead(outcome: 'with_requirement', due: DateTime(2026, 12, 20)),
      now: now,
    );
    expect(step.title, 'Prepara la propuesta antes del 20/12');
    expect(step.urgent, isFalse);
  });

  test('con oportunidad manda Pipeline, aunque haya requerimiento', () {
    final step = leadNextStep(
      _lead(outcome: 'with_requirement', hasOpportunity: true),
      now: now,
    );
    expect(step.title, 'Gestiona la oportunidad');
  });

  test('cerrado no admite nuevos contactos', () {
    final step = leadNextStep(_lead(status: 'LOST'), now: now);
    expect(step.body, 'No admite nuevos contactos.');
  });
}
