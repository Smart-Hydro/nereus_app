import 'package:flutter/widgets.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';

/// Columnas del tablero de prospectos.
enum LeadColumn {
  notContacted('No contactado'),
  withoutRequirement('Sin acción'),
  converted('Oportunidad'),
  withRequirement('Acción activa'),
  closedRequirement('Acciones cerradas'),
  lost('Archivar');

  const LeadColumn(this.label);

  final String label;
}

/// El cierre del prospecto manda; después, tener oportunidad. Luego los
/// requerimientos: alguno abierto es "activo"; si tuvo y todos están cerrados,
/// espera retroalimentación; "sin requerimiento" es solo el que nunca tuvo uno.
/// Si la API no informa los conteos, manda el resultado del último contacto.
LeadColumn leadColumnOf(LeadItem lead) {
  if (lead.status == 'LOST' || lead.status == 'ARCHIVED') {
    return LeadColumn.lost;
  }
  if (lead.status == 'CONVERTED' || lead.hasOpportunity) {
    return LeadColumn.converted;
  }
  if ((lead.openRequirements ?? 0) > 0) return LeadColumn.withRequirement;
  if ((lead.closedRequirements ?? 0) > 0) return LeadColumn.closedRequirement;
  return switch (lead.requirementOutcome) {
    'with_requirement' => LeadColumn.withRequirement,
    'without_requirement' => LeadColumn.withoutRequirement,
    _ => LeadColumn.notContacted,
  };
}

/// Destinos permitidos desde [from]. Nunca se vuelve a "No contactado", los
/// requerimientos cerrados no son destino (se llega al cerrarlos), lo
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
      // Quien ya tuvo requerimientos no vuelve a "sin requerimiento".
      if (column != from &&
          !(column == LeadColumn.withoutRequirement &&
              from == LeadColumn.closedRequirement))
        column,
  ];
}

/// Fecha del requerimiento ya pasada en un prospecto que sigue en gestión.
bool leadRequirementOverdue(LeadItem lead, {DateTime? now}) {
  final due = lead.requirementDueDate;
  if (due == null || leadColumnOf(lead) != LeadColumn.withRequirement) {
    return false;
  }
  if (lead.isClosed) {
    return false;
  }
  final today = now ?? leadClock();
  return DateTime(
    due.year,
    due.month,
    due.day,
  ).isBefore(DateTime(today.year, today.month, today.day));
}

/// Reloj de las reglas del tablero. Los tests de pantalla lo fijan para que
/// "N días sin contacto" no cambie con el día en que corren.
@visibleForTesting
DateTime Function() leadClock = DateTime.now;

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
    now ?? leadClock(),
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
      ? 'sin acción'
      : contactChannelLabels[lead.lastContactChannel] ??
            lead.lastContactChannelName;
  return detail == null ? null : 'Última acción: $detail';
}

/// Fecha del último registro para tabla y CSV (vacío si no hay dato).
String leadLastRequirementValue(LeadItem lead) => [
  if (lead.lastContactAt != null) NereusFormat.date(lead.lastContactAt),
  if (lead.requirementOutcome == 'without_requirement') 'sin acción',
].join(' · ');

const contactChannelLabels = <String, String>{
  'CALL': 'Llamada',
  'EMAIL': 'Correo',
  'MEETING': 'Reunión',
  'OTHER': 'Otro',
};

/// Alertas de una columna del tablero de prospectos.
class LeadColumnStats {
  const LeadColumnStats({required this.overdue, required this.stale});

  /// Requerimientos con fecha vencida.
  final int overdue;

  /// Prospectos abiertos sin contacto desde hace [leadStaleDays] días o más.
  final int stale;

  bool get isEmpty => overdue == 0 && stale == 0;
}

LeadColumnStats leadColumnStatsOf(Iterable<LeadItem> leads, {DateTime? now}) {
  var overdue = 0;
  var stale = 0;
  for (final lead in leads) {
    if (leadRequirementOverdue(lead, now: now)) overdue++;
    final days = leadDaysWithoutContact(lead, now: now);
    if (days != null && days >= leadStaleDays) stale++;
  }
  return LeadColumnStats(overdue: overdue, stale: stale);
}
