import 'package:nereus_app/features/crm/domain/lead_requirement.dart';

/// Historial demo por prospecto, del más reciente al más antiguo.
Map<String, List<LeadRequirementItem>> fixtureLeadRequirements() => {
  'lead-1': [
    LeadRequirementItem(
      id: 'req-2',
      outcome: 'with_requirement',
      outcomeDisplay: 'Con requerimiento',
      channel: 'MEETING',
      channelDisplay: 'Reunión',
      text: 'Telemetría de nivel y caudal en 3 pozos, con alerta de freático.',
      dueDate: DateTime(2026, 12),
      assignedToName: 'Martín Soto',
      createdByName: 'Martín Soto',
      created: DateTime(2026, 11, 20, 10, 30),
    ),
    LeadRequirementItem(
      id: 'req-1',
      outcome: 'without_requirement',
      outcomeDisplay: 'Sin requerimiento',
      channel: 'CALL',
      channelDisplay: 'Llamada',
      reason: 'Estaba evaluando presupuesto.',
      createdByName: 'Josefa Lagos',
      created: DateTime(2026, 11, 5, 16),
    ),
  ],
  'lead-2': [
    LeadRequirementItem(
      id: 'req-3',
      outcome: 'without_requirement',
      outcomeDisplay: 'Sin requerimiento',
      channel: 'CALL',
      channelDisplay: 'Llamada',
      reason: 'Solo pidió precios. El proyecto queda para el próximo año.',
      createdByName: 'Josefa Lagos',
      created: DateTime(2026, 11, 12, 12, 15),
    ),
  ],
};
