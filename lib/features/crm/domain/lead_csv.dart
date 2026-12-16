import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_board.dart';

/// Encabezados del CSV de prospectos (en ese orden).
const leadCsvHeaders = <String>[
  'Nombre',
  'Empresa',
  'Estado',
  'Requerimiento',
  'Fecha del requerimiento',
  'Responsable',
  'Último requerimiento',
  'Fecha de creación',
];

/// CSV con separador `;` (Excel en Chile) y BOM UTF-8 para tildes.
String leadsToCsv(List<LeadItem> leads) {
  final buffer = StringBuffer('﻿')
    ..writeln(leadCsvHeaders.map(_cell).join(';'));
  for (final lead in leads) {
    buffer.writeln(leadCsvRow(lead).map(_cell).join(';'));
  }
  return buffer.toString();
}

List<String> leadCsvRow(LeadItem lead) => [
  lead.name,
  lead.company ?? '',
  leadStatusLabel(lead.status),
  _outcomeLabel(lead.requirementOutcome),
  lead.requirementDueDate == null
      ? ''
      : NereusFormat.dateOf(lead.requirementDueDate!),
  lead.requirementAssignedToName ?? lead.assignedToName ?? '',
  leadLastRequirementValue(lead),
  lead.createdAt == null ? '' : NereusFormat.date(lead.createdAt),
];

String _outcomeLabel(String? outcome) => switch (outcome) {
  'with_requirement' => 'Con requerimiento',
  'without_requirement' => 'Sin requerimiento',
  _ => 'No contactado',
};

/// Escapa comillas, separadores y saltos de línea (RFC 4180).
String _cell(String value) {
  final needsQuotes =
      value.contains(';') ||
      value.contains('"') ||
      value.contains('\n') ||
      value.contains('\r');
  if (!needsQuotes) return value;
  return '"${value.replaceAll('"', '""')}"';
}
