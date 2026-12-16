import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_board.dart';
import 'package:nereus_app/features/crm/domain/lead_calendar.dart';

/// "Creado dd-mm-aaaa" y, si hay requerimiento con fecha, "Vence" o "Vencida".
/// Null cuando el prospecto no tiene ninguna de las dos fechas.
String? leadDatesLine(LeadItem lead, {DateTime? now}) {
  final parts = <String>[];
  final created = lead.createdAt;
  if (created != null) {
    parts.add('Creado ${NereusFormat.dateOf(created.toLocal())}');
  }
  final due = lead.requirementDueDate;
  if (due != null && lead.requirementOutcome == 'with_requirement') {
    final overdue = leadRequirementOverdue(lead, now: now);
    parts.add('${overdue ? 'Vencida' : 'Vence'} ${NereusFormat.dateOf(due)}');
  }
  return parts.isEmpty ? null : parts.join(' · ');
}

/// Una columna del tablero de esfuerzo: un cliente (empresa) o prospecto.
class EffortColumn {
  EffortColumn({required this.label, required this.leadId});

  final String label;
  final String leadId;
  final List<LeadCalendarEvent> events = [];

  /// Requerimientos, contactos y actividades realizadas (cantidad de acciones).
  int get effort => events
      .where(
        (e) =>
            e.type == 'requirement' ||
            e.type == 'contact' ||
            (e.type == 'activity' && e.done),
      )
      .length;
}

/// Agrupa eventos por empresa (si existe) o nombre del prospecto, ordenados
/// por esfuerzo. [most] = true: de mayor a menor; false: de menor a mayor.
/// Los eventos de tipo encuesta se ignoran.
List<EffortColumn> effortColumns({
  required List<LeadCalendarEvent> events,
  required List<LeadItem> leads,
  bool most = true,
}) {
  final companyById = {
    for (final lead in leads) lead.id: (lead.company ?? '').trim(),
  };
  final byKey = <String, EffortColumn>{};
  for (final event in events) {
    if (event.type == 'survey') continue;
    final leadId = event.leadId;
    if (leadId == null) continue;
    final company = companyById[leadId] ?? '';
    final name = (event.leadName ?? '').trim();
    final label = company.isNotEmpty
        ? company
        : name.isNotEmpty
        ? name
        : 'Sin nombre';
    final column = byKey.putIfAbsent(
      label.toLowerCase(),
      () => EffortColumn(label: label, leadId: leadId),
    );
    column.events.add(event);
  }
  final columns = byKey.values.toList()
    ..sort((a, b) {
      final byEffort = b.effort.compareTo(a.effort);
      return byEffort != 0 ? byEffort : a.label.compareTo(b.label);
    });
  return most ? columns : columns.reversed.toList();
}
