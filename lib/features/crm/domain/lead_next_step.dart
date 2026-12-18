import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_board.dart';

/// Sugerencia de próximo paso para el prospecto, según su estado y requerimiento.
class LeadNextStep {
  const LeadNextStep({
    required this.title,
    required this.body,
    this.urgent = false,
  });

  final String title;
  final String body;

  /// `true` si el paso no puede esperar (requerimiento vencido).
  final bool urgent;
}

/// Próximo paso sugerido. Solo orienta: no cambia el estado del prospecto.
LeadNextStep leadNextStep(LeadItem lead, {DateTime? now}) {
  if (lead.status == 'CONVERTED') {
    return const LeadNextStep(
      title: 'Cliente creado',
      body: 'Revisa la ficha del cliente y sus cotizaciones.',
    );
  }
  if (lead.status == 'LOST' || lead.status == 'ARCHIVED') {
    return const LeadNextStep(
      title: 'Prospecto cerrado',
      body: 'No admite nuevos contactos.',
    );
  }
  if (lead.hasOpportunity) {
    return const LeadNextStep(
      title: 'Gestiona la oportunidad',
      body: 'Sigue el avance y las cotizaciones en Pipeline.',
    );
  }
  if (leadRequirementOverdue(lead, now: now)) {
    return const LeadNextStep(
      title: 'Requerimiento vencido',
      body: 'Contacta de nuevo y reprograma la fecha comprometida.',
      urgent: true,
    );
  }
  switch (lead.requirementOutcome) {
    case 'with_requirement':
      final due = lead.requirementDueDate;
      return LeadNextStep(
        title: due == null
            ? 'Define una fecha y prepara la propuesta'
            : 'Prepara la propuesta antes del ${_dmy(due)}',
        body: 'Crea la oportunidad para llevar el requerimiento al Pipeline.',
      );
    case 'without_requirement':
      return const LeadNextStep(
        title: 'Agenda un nuevo contacto',
        body:
            'Sin requerimiento por ahora. Registra el siguiente contacto '
            'cuando haya novedades.',
      );
    default:
      if (lead.status == 'NEW') {
        return const LeadNextStep(
          title: 'Haz el primer contacto',
          body:
              'Registra la llamada, correo o reunión y confirma si hay '
              'requerimiento.',
        );
      }
      return const LeadNextStep(
        title: 'Confirma si hay requerimiento',
        body: 'Registra un contacto con el resultado.',
      );
  }
}

String _dmy(DateTime day) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(day.day)}/${two(day.month)}';
}
