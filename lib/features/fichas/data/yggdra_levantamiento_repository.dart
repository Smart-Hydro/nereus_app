import 'package:dio/dio.dart';
import 'package:nereus_app/core/json_util.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/features/fichas/domain/ficha_mapping.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/domain/ficha_repository.dart';

class YggdraLevantamientoRepository implements LevantamientoRepository {
  YggdraLevantamientoRepository({required Dio dio}) : _dio = dio;

  final Dio _dio;

  Never _rethrow(Object error, StackTrace stack) {
    throw ApiError.fromAny(error, stack);
  }

  String _slug(String title) {
    final base = slugify(title);
    final raw =
        '${base.isEmpty ? 'levantamiento' : base}-${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}';
    return raw.length <= 80 ? raw : raw.substring(0, 80);
  }

  /// Recorre las páginas: la tabla filtra sobre el listado completo.
  Future<List<Map<String, dynamic>>> _all(
    String path,
    Map<String, dynamic> query,
  ) async {
    final rows = <Map<String, dynamic>>[];
    for (var page = 1; page <= 20; page++) {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: {
          ...query,
          'page_size': 100,
          if (page > 1) 'page': page,
        },
      );
      rows.addAll(asResults(response.data));
      final data = response.data;
      if (data is! Map || data['next'] == null) break;
    }
    return rows;
  }

  @override
  Future<List<LevantamientoTemplate>> templates() async {
    try {
      final response = await _dio.get<dynamic>(
        '/api/surveys/templates/',
        queryParameters: {'page_size': 100},
      );
      return asResults(response.data)
          .map(LevantamientoTemplate.fromJson)
          .toList();
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  @override
  Future<LevantamientoTemplate> createTemplate({
    required String name,
    required List<LevantamientoQuestion> questions,
    String? description,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/surveys/templates/',
        data: {
          'name': name,
          if (description != null) 'description': description,
          'survey_type': 'CUSTOM',
          'questions': [for (final question in questions) question.toJson()],
        },
      );
      return LevantamientoTemplate.fromJson(response.data ?? {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  @override
  Future<LevantamientoTemplate> saveTemplate({
    required String id,
    required String name,
    required List<LevantamientoQuestion> questions,
  }) async {
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        '/api/surveys/templates/$id/',
        data: {
          'name': name,
          'questions': [for (final question in questions) question.toJson()],
        },
      );
      return LevantamientoTemplate.fromJson(response.data ?? {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  @override
  Future<void> deleteTemplate(String id) async {
    try {
      await _dio.delete<dynamic>('/api/surveys/templates/$id/');
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  @override
  Future<List<Levantamiento>> list() async {
    try {
      final rows = await _all('/api/surveys/surveys/', {
        'survey_type': 'CUSTOM',
      });
      return rows.map(Levantamiento.fromJson).toList();
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  @override
  Future<Levantamiento> retrieve(String id) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/surveys/surveys/$id/',
      );
      return Levantamiento.fromJson(response.data ?? {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  @override
  Future<Levantamiento> bySlug(String slug) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/surveys/public/$slug/',
      );
      return Levantamiento.fromJson(response.data ?? {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  @override
  Future<Levantamiento> publish({
    required String title,
    required List<LevantamientoQuestion> questions,
    String? businessLineId,
    String? clientId,
    String? plantId,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/surveys/surveys/',
        data: {
          'title': title,
          'survey_type': 'CUSTOM',
          'status': 'ACTIVE',
          'slug': _slug(title),
          if (clientId != null) 'client': int.tryParse(clientId) ?? clientId,
          if (plantId != null) 'plant': plantId,
          if (businessLineId != null) 'business_line': businessLineId,
          'questions': [for (final question in questions) question.toJson()],
        },
      );
      return Levantamiento.fromJson(response.data ?? {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  @override
  Future<Levantamiento> save({
    required String id,
    required String title,
    required List<LevantamientoQuestion> questions,
  }) async {
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        '/api/surveys/surveys/$id/',
        data: {
          'title': title,
          'questions': [for (final question in questions) question.toJson()],
        },
      );
      return Levantamiento.fromJson(response.data ?? {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  @override
  Future<void> delete(String id) async {
    try {
      await _dio.delete<dynamic>('/api/surveys/surveys/$id/');
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  @override
  Future<LevantamientoRespuesta> submit({
    required String surveyId,
    required Map<String, Object?> answers,
    String? clientId,
    String? contact,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/surveys/responses/',
        data: {
          'survey': surveyId,
          'answers': answers,
          if (clientId != null) 'client': int.tryParse(clientId) ?? clientId,
          if ((contact ?? '').isNotEmpty) 'respondent_name': contact,
        },
      );
      return LevantamientoRespuesta.fromJson(response.data ?? {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  @override
  Future<LevantamientoRespuesta> updateResponse({
    required String id,
    required Map<String, Object?> answers,
  }) async {
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        '/api/surveys/responses/$id/',
        data: {'answers': answers},
      );
      return LevantamientoRespuesta.fromJson(response.data ?? {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  @override
  Future<SurveyFile> uploadAttachment({
    required String surveyId,
    required String name,
    required List<int> bytes,
    String? clientId,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/surveys/attachments/',
        data: FormData.fromMap({
          'survey': surveyId,
          if (clientId != null) 'client': clientId,
          'file': MultipartFile.fromBytes(bytes, filename: name),
        }),
      );
      return SurveyFile.fromJson(response.data ?? {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  @override
  Future<List<int>> downloadAttachment(String url) async {
    try {
      final base = Uri.parse(_dio.options.baseUrl);
      final target = Uri.parse(url).hasScheme
          ? url
          : base.resolve(url).toString();
      final response = await _dio.get<List<int>>(
        target,
        options: Options(responseType: ResponseType.bytes),
      );
      return response.data ?? const [];
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  @override
  Future<List<LevantamientoRespuesta>> responses({
    String? surveyId,
    String? clientId,
  }) async {
    try {
      final rows = await _all('/api/surveys/responses/', {
        if (surveyId != null) 'survey': surveyId,
        if (clientId != null) 'client': clientId,
      });
      return rows.map(LevantamientoRespuesta.fromJson).toList();
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  @override
  Future<void> respondPublic({
    required String slug,
    required Map<String, Object?> answers,
  }) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        '/api/surveys/public/$slug/respond/',
        data: {'answers': answers, 'channel': 'web'},
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }
}
