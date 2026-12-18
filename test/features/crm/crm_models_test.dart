import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';

void main() {
  test('opportunity parses list payload and money', () {
    final item = OpportunityItem.fromJson(const {
      'id': 'op-1',
      'title': 'Pozo Nahuen',
      'stage': 'stage-1',
      'stage_name': 'Propuesta',
      'client': 'cli-1',
      'client_name': 'Agrícola Nahuen',
      'estimated_value': '1500000.00',
      'weighted_value': '900000.00',
      'expected_close_date': '2026-11-02',
    });

    expect(item.stageId, 'stage-1');
    expect(item.clientName, 'Agrícola Nahuen');
    expect(item.estimatedValue, 1500000);
    expect(clp(item.estimatedValue), r'$1.500.000');
  });

  test('lead can convert only with a requirement', () {
    final fresh = LeadItem.fromJson(const {
      'id': 'l1',
      'first_name': 'Ana',
      'last_name': 'Soto',
      'status': 'NEW',
      'company': 'Fundo El Boldo',
    });
    final ready = LeadItem.fromJson(const {
      'id': 'l2',
      'first_name': 'Ana',
      'status': 'QUALIFIED',
      'requirement_outcome': 'with_requirement',
    });
    final blocked = LeadItem.fromJson(const {
      'id': 'l3',
      'first_name': 'Ana',
      'status': 'CONTACTED',
      'requirement_outcome': 'without_requirement',
    });
    expect(fresh.name, 'Ana Soto');
    expect(fresh.canConvert, isFalse);
    expect(ready.canConvert, isTrue);
    expect(blocked.canConvert, isFalse);
    expect(leadStatusLabel('CONTACTED'), 'Contactado');
  });

  test('el listado de prospectos trae el texto del requerimiento', () {
    final item = LeadItem.fromJson(const {
      'id': 'l4',
      'first_name': 'Ana',
      'requirement_outcome': 'with_requirement',
      'requirement_text': 'Telemetría en 3 pozos',
    });
    expect(item.requirementOutcome, 'with_requirement');
    expect(item.requirementText, 'Telemetría en 3 pozos');
    final noReq = LeadItem.fromJson(const {
      'id': 'l5',
      'first_name': 'Luis',
      'requirement_outcome': 'without_requirement',
      'no_requirement_reason': 'Sin presupuesto',
    });
    expect(noReq.noRequirementReason, 'Sin presupuesto');
  });

  test('proposal falls back to notes when there is no product', () {
    final item = ProposalItem.fromJson(const {
      'id': 'p-1',
      'quantity': '2',
      'unit_price': '1000',
      'notes': 'Visita de terreno',
    });
    expect(item.label, 'Visita de terreno');
  });
}
