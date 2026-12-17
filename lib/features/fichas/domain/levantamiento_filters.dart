import 'package:flutter/foundation.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';

enum LevantamientoTab {
  completed('Completados'),
  incomplete('Incompletos'),
  unassigned('Sin asignar');

  const LevantamientoTab(this.label);

  final String label;

  bool accepts(Levantamiento row) => switch (this) {
    completed => !row.isUnassigned && row.isCompleted,
    incomplete => !row.isUnassigned && !row.isCompleted,
    unassigned => row.isUnassigned,
  };
}

/// Empresa → Planta → Contacto. Cambiar un nivel limpia los siguientes.
@immutable
class LevantamientoFilter {
  const LevantamientoFilter({this.clientId, this.plantId, this.contact});

  final String? clientId;
  final String? plantId;
  final String? contact;

  bool accepts(Levantamiento row, Map<String, String> contacts) =>
      (clientId == null || row.clientId == clientId) &&
      (plantId == null || row.plantId == plantId) &&
      (contact == null || contacts[row.id] == contact);
}

/// Contacto de cada levantamiento: el de su respuesta más reciente con nombre.
Map<String, String> contactsBySurvey(List<LevantamientoRespuesta> responses) {
  final rows = [...responses]
    ..sort(
      (a, b) => (b.createdAt ?? DateTime(0)).compareTo(
        a.createdAt ?? DateTime(0),
      ),
    );
  final contacts = <String, String>{};
  for (final row in rows) {
    final contact = row.contact;
    if (contact != null) contacts.putIfAbsent(row.surveyId, () => contact);
  }
  return contacts;
}

/// Las opciones de cada nivel salen de las filas que deja el nivel anterior.
({
  Map<String, String> clients,
  Map<String, String> plants,
  List<String> contacts,
})
levantamientoOptions(
  List<Levantamiento> rows,
  LevantamientoFilter filter,
  Map<String, String> contacts,
) {
  final clients = <String, String>{};
  final plants = <String, String>{};
  final names = <String>{};
  final byClient = LevantamientoFilter(clientId: filter.clientId);
  final byPlant = LevantamientoFilter(
    clientId: filter.clientId,
    plantId: filter.plantId,
  );
  for (final row in rows) {
    final clientId = row.clientId;
    if (clientId == null) continue;
    clients[clientId] = row.clientName ?? 'Empresa $clientId';
    final plantId = row.plantId;
    if (plantId != null && byClient.accepts(row, contacts)) {
      plants[plantId] = row.plantName ?? 'Planta';
    }
    final contact = contacts[row.id];
    if (contact != null && byPlant.accepts(row, contacts)) names.add(contact);
  }
  return (
    clients: _byName(clients),
    plants: _byName(plants),
    contacts: names.toList()..sort(),
  );
}

Map<String, String> _byName(Map<String, String> source) => Map.fromEntries(
  source.entries.toList()
    ..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase())),
);

/// Dónde está cada levantamiento en el trabajo de terreno: llenarlo, cotizarlo
/// y listo. Los antiguos sin empresa van aparte hasta que se asignen.
enum LevantamientoStage {
  toFill('Por llenar'),
  ready('Listos para cotizar'),
  quoted('Cotizados'),
  unassigned('Sin empresa');

  const LevantamientoStage(this.label);

  final String label;
}

LevantamientoStage levantamientoStageOf(Levantamiento row) {
  if (row.isUnassigned) return LevantamientoStage.unassigned;
  if (row.quotationId != null) return LevantamientoStage.quoted;
  return row.isCompleted ? LevantamientoStage.ready : LevantamientoStage.toFill;
}

/// Busca por título, empresa, planta, línea de negocio o contacto.
bool levantamientoMatches(
  Levantamiento row,
  String query, {
  String? contact,
}) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty) return true;
  return [
    row.title,
    row.clientName,
    row.plantName,
    row.businessLineName,
    contact,
  ].any((field) => (field ?? '').toLowerCase().contains(needle));
}

/// Primera etapa con trabajo pendiente: lo que la persona debería ver al abrir.
LevantamientoStage? firstActiveStage(Iterable<Levantamiento> rows) {
  for (final stage in const [
    LevantamientoStage.toFill,
    LevantamientoStage.ready,
    LevantamientoStage.quoted,
    LevantamientoStage.unassigned,
  ]) {
    if (rows.any((row) => levantamientoStageOf(row) == stage)) return stage;
  }
  return null;
}
