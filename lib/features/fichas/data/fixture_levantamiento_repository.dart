import 'package:nereus_app/features/crm/providers/business_line_providers.dart';
import 'package:nereus_app/features/fichas/data/fixture_store.dart';
import 'package:nereus_app/features/fichas/domain/ficha_mapping.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/domain/ficha_repository.dart';

class FixtureLevantamientoRepository implements LevantamientoRepository {
  FixtureLevantamientoRepository(this._store);

  final FixtureStore _store;

  @override
  Future<int> pendingCount() async => 0;

  @override
  Future<SyncReport> syncPending({AfterSubmit? afterSubmit}) async =>
      const SyncReport();

  @override
  Future<void> prefetch() async {}

  @override
  Future<List<int>?> pendingFile(String url) async => null;

  /// Calcula lo mismo que el API: completo si tiene respuesta, cotizable si
  /// además tiene empresa y aún no hay cotización.
  Levantamiento _view(Map<String, dynamic> row) {
    final dates = [
      for (final response in _store.responses.values)
        if (response['survey'] == row['id']) '${response['created']}',
    ]..sort();
    final client = row['client'];
    return Levantamiento.fromJson({
      ...row,
      'client_name': _store.clients['$client']?['name'],
      'is_completed': dates.isNotEmpty,
      'completed_at': dates.firstOrNull,
      'can_create_quotation':
          client != null && dates.isNotEmpty && row['quotation_id'] == null,
    });
  }

  @override
  Future<List<LevantamientoTemplate>> templates() async {
    return [
      for (final row in _store.templates.values)
        LevantamientoTemplate.fromJson(row),
    ];
  }

  @override
  Future<LevantamientoTemplate> createTemplate({
    required String name,
    required List<LevantamientoQuestion> questions,
    String? description,
  }) async {
    final id = _store.nextId('tpl');
    final row = {
      'id': id,
      'name': name,
      'description': description,
      'survey_type': 'CUSTOM',
      'questions': [for (final question in questions) question.toJson()],
    };
    _store.templates[id] = row;
    return LevantamientoTemplate.fromJson(row);
  }

  @override
  Future<LevantamientoTemplate> saveTemplate({
    required String id,
    required String name,
    required List<LevantamientoQuestion> questions,
  }) async {
    final row = _store.templates[id];
    if (row == null) {
      throw StateError('Plantilla no encontrada');
    }
    row['name'] = name;
    row['questions'] = [for (final question in questions) question.toJson()];
    return LevantamientoTemplate.fromJson(row);
  }

  @override
  Future<void> deleteTemplate(String id) async {
    _store.templates.remove(id);
  }

  @override
  Future<List<Levantamiento>> list() async {
    return [
      for (final row in _store.surveys.values) _view(row),
    ];
  }

  @override
  Future<Levantamiento> retrieve(String id) async {
    final row = _store.surveys[id];
    if (row == null) {
      throw StateError('Levantamiento no encontrado');
    }
    return _view(row);
  }

  @override
  Future<Levantamiento> bySlug(String slug) async {
    for (final row in _store.surveys.values) {
      if (row['slug'] == slug) return _view(row);
    }
    throw StateError('Enlace no encontrado');
  }

  @override
  Future<Levantamiento> publish({
    required String title,
    required List<LevantamientoQuestion> questions,
    String? businessLineId,
    String? clientId,
    String? plantId,
  }) async {
    final id = _store.nextId('sv');
    final slug = slugify(title);
    final row = {
      'id': id,
      'title': title,
      'slug': slug.isEmpty ? id : slug,
      'status': 'ACTIVE',
      'survey_type': 'CUSTOM',
      'client': clientId,
      'plant': plantId,
      'plant_name': _store.plants[clientId]
          ?.where((plant) => plant.id == plantId)
          .firstOrNull
          ?.name,
      'created': DateTime.now().toIso8601String(),
      'business_line': businessLineId,
      'business_line_name': demoBusinessLines
          .where((line) => line.id == businessLineId)
          .firstOrNull
          ?.name,
      'questions': [for (final question in questions) question.toJson()],
    };
    _store.surveys[id] = row;
    return _view(row);
  }

  @override
  Future<Levantamiento> save({
    required String id,
    required String title,
    required List<LevantamientoQuestion> questions,
  }) async {
    final row = _store.surveys[id];
    if (row == null) {
      throw StateError('Levantamiento no encontrado');
    }
    row['title'] = title;
    row['questions'] = [for (final question in questions) question.toJson()];
    return _view(row);
  }

  @override
  Future<void> delete(String id) async {
    _store.surveys.remove(id);
    _store.responses.removeWhere((_, row) => row['survey'] == id);
  }

  @override
  Future<LevantamientoRespuesta> submit({
    required String surveyId,
    required Map<String, Object?> answers,
    String? clientId,
    String? contact,
  }) async {
    final id = _store.nextId('rsp');
    final row = {
      'id': id,
      'survey': surveyId,
      'client': clientId,
      'answers': answers,
      'respondent_name': contact,
      'created': DateTime.now().toIso8601String(),
    };
    _store.responses[id] = row;
    return LevantamientoRespuesta.fromJson(row);
  }

  @override
  Future<LevantamientoRespuesta> updateResponse({
    required String id,
    required Map<String, Object?> answers,
    String? clientId,
  }) async {
    final row = _store.responses[id];
    if (row == null) throw StateError('Respuesta no encontrada');
    row['answers'] = answers;
    return LevantamientoRespuesta.fromJson(row);
  }

  final _files = <String, List<int>>{};

  @override
  Future<SurveyFile> uploadAttachment({
    required String surveyId,
    required String name,
    required List<int> bytes,
    String? clientId,
  }) async {
    final url = '/media/survey_attachments/$surveyId/$name';
    _files[url] = bytes;
    return SurveyFile(url: url, name: name);
  }

  @override
  Future<List<int>> downloadAttachment(String url) async =>
      _files[url] ?? const [];

  @override
  Future<void> respondPublic({
    required String slug,
    required Map<String, Object?> answers,
  }) async {
    final survey = await bySlug(slug);
    await submit(surveyId: survey.id, answers: answers);
  }

  @override
  Future<List<LevantamientoRespuesta>> responses({
    String? surveyId,
    String? clientId,
  }) async {
    return [
      for (final row in _store.responses.values)
        if ((surveyId == null || row['survey'] == surveyId) &&
            (clientId == null || '${row['client']}' == clientId))
          LevantamientoRespuesta.fromJson(row),
    ];
  }
}
