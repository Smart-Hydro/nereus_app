import 'package:flutter/widgets.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';

/// Columnas del tablero de prospectos.
enum LeadColumn {
  notContacted('No contactado'),
  withRequirement('Con requerimiento'),
  withoutRequirement('Sin requerimiento'),
  converted('Convertido a oportunidad'),
  lost('Perdido/Archivado');

  const LeadColumn(this.label);

  final String label;
}

/// El cierre del prospecto manda; después, tener oportunidad; y al final el
/// resultado del último contacto (`requirement_outcome`).
LeadColumn leadColumnOf(LeadItem lead) {
  if (lead.status == 'LOST' || lead.status == 'ARCHIVED') {
    return LeadColumn.lost;
  }
  if (lead.status == 'CONVERTED' || lead.hasOpportunity) {
    return LeadColumn.converted;
  }
  return switch (lead.requirementOutcome) {
    'with_requirement' => LeadColumn.withRequirement,
    'without_requirement' => LeadColumn.withoutRequirement,
    _ => LeadColumn.notContacted,
  };
}

/// Destinos permitidos desde [from]. Nunca se vuelve a "No contactado", lo
/// cerrado no se reabre y lo que ya tiene oportunidad se gestiona en Pipeline.
List<LeadColumn> leadMoveTargets(LeadItem lead, LeadColumn from) {
  if (from == LeadColumn.lost || from == LeadColumn.converted) return const [];
  return [
    for (final column in const [
      LeadColumn.withRequirement,
      LeadColumn.withoutRequirement,
      LeadColumn.converted,
      LeadColumn.lost,
    ])
      if (column != from) column,
  ];
}

/// Fecha del requerimiento ya pasada en un prospecto que sigue en gestión.
bool leadRequirementOverdue(LeadItem lead, {DateTime? now}) {
  final due = lead.requirementDueDate;
  if (due == null || lead.requirementOutcome != 'with_requirement') {
    return false;
  }
  if (lead.isClosed) {
    return false;
  }
  final today = now ?? DateTime.now();
  return DateTime(
    due.year,
    due.month,
    due.day,
  ).isBefore(DateTime(today.year, today.month, today.day));
}

/// Desde cuántos días sin contacto se resalta.
const leadStaleDays = 7;

/// Días sin contacto de un prospecto abierto. Usa el último contacto y, si
/// nunca lo hubo, la creación. Null si no hay fecha que lo respalde.
int? leadDaysWithoutContact(LeadItem lead, {DateTime? now}) {
  if (lead.isClosed) return null;
  final never =
      lead.status == 'NEW' &&
      lead.notContacted &&
      lead.lastContactChannel == null;
  final since = lead.lastContactAt ?? (never ? lead.createdAt : null);
  if (since == null) return null;
  DateTime day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  final days = day(
    now ?? DateTime.now(),
  ).difference(day(since.toLocal())).inDays;
  return days < 0 ? 0 : days;
}

/// Hasta dos iniciales: "Agrícola Los Robles" → "AL".
String leadInitials(String name) {
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  final letters = words.take(2).map((w) => w.characters.first).join();
  return letters.isEmpty ? '?' : letters.toUpperCase();
}

/// Marca de la tarjeta sobre el último registro. Si fue sin requerimiento se
/// dice tal cual; si no hay dato, null.
String? leadLastRequirementLabel(LeadItem lead) {
  final detail = lead.requirementOutcome == 'without_requirement'
      ? 'sin requerimiento'
      : contactChannelLabels[lead.lastContactChannel] ??
            lead.lastContactChannelName;
  return detail == null ? null : 'Último requerimiento: $detail';
}

/// Fecha del último registro para tabla y CSV (vacío si no hay dato).
String leadLastRequirementValue(LeadItem lead) => [
  if (lead.lastContactAt != null) NereusFormat.date(lead.lastContactAt),
  if (lead.requirementOutcome == 'without_requirement') 'sin requerimiento',
].join(' · ');

const contactChannelLabels = <String, String>{
  'CALL': 'Llamada',
  'EMAIL': 'Correo',
  'MEETING': 'Reunión',
  'OTHER': 'Otro',
};
