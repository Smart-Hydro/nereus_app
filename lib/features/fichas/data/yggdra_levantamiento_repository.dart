import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:nereus_app/core/cache/read_cache.dart';
import 'package:nereus_app/core/json_util.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/features/fichas/data/levantamiento_outbox.dart';
import 'package:nereus_app/features/fichas/domain/ficha_mapping.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/domain/ficha_repository.dart';

class YggdraLevantamientoRepository implements LevantamientoRepository {
  YggdraLevantamientoRepository({required Dio dio, ReadCache? cache})
    : _dio = dio,
      _cache = cache,
      _outbox = cache == null ? null : LevantamientoOutbox(cache);

  final Dio _dio;
  final ReadCache? _cache;
  final LevantamientoOutbox? _outbox;
  var _syncing = false;

  bool _isOffline(Object error) =>
      ApiError.fromAny(error).isNetwork;

  /// Trae filas del servidor y las guarda en el teléfono; sin conexión sirve
  /// la última copia guardada.
  Future<List<Map<String, dynamic>>> _rowsCached(
    String key,
    Future<List<Map<String, dynamic>>> Function() fetch,
  ) async {
    final cache = _cache;
    try {
      final rows = await fetch();
      await cache?.putJson(key, {'rows': rows});
      return rows;
    } on Object catch (error) {
      if (cache == null || !_isOffline(error)) rethrow;
      final saved = (await cache.getJson(key))?['rows'];
      if (saved is! List) rethrow;
      return [
        for (final row in saved)
          if (row is Map) Map<String, dynamic>.from(row),
      ];
    }
  }

  Future<Map<String, dynamic>> _rowCached(
    String key,
    Future<Map<String, dynamic>> Function() fetch,
  ) async {
    final cache = _cache;
    try {
      final row = await fetch();
      await cache?.putJson(key, row);
      return row;
    } on Object catch (error) {
      if (cache == null || !_isOffline(error)) rethrow;
      final saved = await cache.getJson(key);
      if (saved == null) rethrow;
      return saved;
    }
  }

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
      final rows = await _rowsCached('lev/templates', () async {
        final response = await _dio.get<dynamic>(
          '/api/surveys/templates/',
          queryParameters: {'page_size': 100},
        );
        return asResults(response.data);
      });
      return rows.map(LevantamientoTemplate.fromJson).toList();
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
      final rows = await _rowsCached(
        'lev/list',
        () => _all('/api/surveys/surveys/', {'survey_type': 'CUSTOM'}),
      );
      return rows.map(Levantamiento.fromJson).toList();
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  @override
  Future<Levantamiento> retrieve(String id) async {
    try {
      final row = await _rowCached('lev/$id', () async {
        final response = await _dio.get<Map<String, dynamic>>(
          '/api/surveys/surveys/$id/',
        );
        return response.data ?? {};
      });
      return Levantamiento.fromJson(row);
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

  bool _hasPending(Object? value) {
    if (value is String) return isPendingFileUrl(value);
    if (value is List) return value.any(_hasPending);
    if (value is Map) return value.values.any(_hasPending);
    return false;
  }

  Future<LevantamientoRespuesta> _postResponse({
    required String surveyId,
    required Map<String, Object?> answers,
    String? clientId,
    String? contact,
  }) async {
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
  }

  Future<LevantamientoRespuesta> _patchResponse(
    String id,
    Map<String, Object?> answers,
  ) async {
    final response = await _dio.patch<Map<String, dynamic>>(
      '/api/surveys/responses/$id/',
      data: {'answers': answers},
    );
    return LevantamientoRespuesta.fromJson(response.data ?? {});
  }

  Future<SurveyFile> _postAttachment({
    required String surveyId,
    required String name,
    required List<int> bytes,
    String? clientId,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/surveys/attachments/',
      data: FormData.fromMap({
        'survey': surveyId,
        if (clientId != null) 'client': clientId,
        'file': MultipartFile.fromBytes(bytes, filename: name),
      }),
    );
    return SurveyFile.fromJson(response.data ?? {});
  }

  @override
  Future<LevantamientoRespuesta> submit({
    required String surveyId,
    required Map<String, Object?> answers,
    String? clientId,
    String? contact,
  }) async {
    final outbox = _outbox;
    Future<LevantamientoRespuesta> queue() async {
      final id = await outbox!.enqueueSubmit(
        surveyId: surveyId,
        answers: answers,
        clientId: clientId,
        contact: contact,
      );
      return LevantamientoRespuesta(
        id: id,
        surveyId: surveyId,
        clientId: clientId,
        answers: answers,
        createdAt: DateTime.now(),
        contact: contact,
      );
    }

    // Con archivos que aún no se suben, la respuesta espera con ellos.
    if (outbox != null && _hasPending(answers)) return queue();
    try {
      return await _postResponse(
        surveyId: surveyId,
        answers: answers,
        clientId: clientId,
        contact: contact,
      );
    } on Object catch (error, stack) {
      if (outbox != null && _isOffline(error)) return queue();
      _rethrow(error, stack);
    }
  }

  @override
  Future<LevantamientoRespuesta> updateResponse({
    required String id,
    required Map<String, Object?> answers,
    String? clientId,
  }) async {
    final outbox = _outbox;
    Future<LevantamientoRespuesta> queue(String target) async {
      await outbox!.enqueueUpdate(
        id: target,
        answers: answers,
        clientId: clientId,
      );
      return LevantamientoRespuesta(
        id: target,
        surveyId: '',
        clientId: clientId,
        answers: answers,
      );
    }

    var target = id;
    if (outbox != null) {
      target = (await outbox.resolvedIds())[id] ?? id;
      if (isLocalResponseId(target) || _hasPending(answers)) {
        return queue(target);
      }
    }
    try {
      return await _patchResponse(target, answers);
    } on Object catch (error, stack) {
      if (outbox != null && _isOffline(error)) return queue(target);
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
      return await _postAttachment(
        surveyId: surveyId,
        name: name,
        bytes: bytes,
        clientId: clientId,
      );
    } on Object catch (error, stack) {
      final outbox = _outbox;
      if (outbox != null && _isOffline(error)) {
        final id = await outbox.enqueueUpload(
          surveyId: surveyId,
          name: name,
          bytes: bytes,
          clientId: clientId,
        );
        return SurveyFile(url: id, name: name);
      }
      _rethrow(error, stack);
    }
  }

  /// Suma a las respuestas del servidor las que aún están en el teléfono.
  Future<List<LevantamientoRespuesta>> _withPending(
    List<LevantamientoRespuesta> base, {
    String? surveyId,
    String? clientId,
  }) async {
    final outbox = _outbox;
    if (outbox == null) return base;
    final items = await outbox.items();
    if (items.isEmpty) return base;
    final result = [...base];
    for (final item in items) {
      final answers = item['answers'];
      if (answers is! Map) continue;
      final mapped = Map<String, Object?>.from(answers);
      if (item['kind'] == 'submit') {
        if (surveyId != null && item['surveyId'] != surveyId) continue;
        if (clientId != null && item['clientId'] != clientId) continue;
        result.add(
          LevantamientoRespuesta(
            id: '${item['id']}',
            surveyId: '${item['surveyId']}',
            clientId: item['clientId'] as String?,
            answers: mapped,
            createdAt: DateTime.tryParse('${item['createdAt']}'),
            contact: item['contact'] as String?,
          ),
        );
      } else if (item['kind'] == 'update') {
        final index = result.indexWhere((r) => r.id == item['id']);
        if (index < 0) continue;
        final old = result[index];
        result[index] = LevantamientoRespuesta(
          id: old.id,
          surveyId: old.surveyId,
          clientId: old.clientId,
          answers: mapped,
          createdAt: old.createdAt,
          contact: old.contact,
        );
      }
    }
    return result;
  }

  @override
  Future<int> pendingCount() async => await _outbox?.count() ?? 0;

  @override
  Future<List<int>?> pendingFile(String url) async =>
      isPendingFileUrl(url) ? _outbox?.pendingBytes(url) : null;

  @override
  Future<SyncReport> syncPending({AfterSubmit? afterSubmit}) async {
    final outbox = _outbox;
    if (outbox == null || _syncing) return const SyncReport();
    _syncing = true;
    var sent = 0;
    var failed = 0;
    Future<SyncReport> report() async =>
        SyncReport(sent: sent, failed: failed, pending: await outbox.count());
    try {
      // 1. Archivos: las respuestas los citan, así que suben primero.
      for (final item in await outbox.items()) {
        if (item['kind'] != 'upload') continue;
        try {
          final saved = await _postAttachment(
            surveyId: '${item['surveyId']}',
            name: '${item['name']}',
            bytes: base64Decode('${item['data']}'),
            clientId: item['clientId'] as String?,
          );
          await outbox.rememberUrl('${item['id']}', saved.url);
          await outbox.remove('${item['id']}');
          sent += 1;
        } on Object catch (error) {
          if (_isOffline(error)) return await report();
          await outbox.markError(
            '${item['id']}',
            ApiError.fromAny(error).message,
          );
          failed += 1;
        }
      }
      // 2. Respuestas nuevas y correcciones, en el orden en que se hicieron.
      final urls = await outbox.urls();
      for (final item in await outbox.items()) {
        final kind = item['kind'];
        if (kind != 'submit' && kind != 'update') continue;
        final raw = item['answers'];
        final answers = Map<String, Object?>.from(
          rewritePendingUrls(raw is Map ? raw : <String, Object?>{}, urls)!
              as Map,
        );
        if (_hasPending(answers)) {
          failed += 1; // un archivo no subió: se reintenta después
          continue;
        }
        final id = '${item['id']}';
        try {
          if (kind == 'submit') {
            final saved = await _postResponse(
              surveyId: '${item['surveyId']}',
              answers: answers,
              clientId: item['clientId'] as String?,
              contact: item['contact'] as String?,
            );
            await outbox.rememberId(id, saved.id);
          } else {
            await _patchResponse(id, answers);
          }
          await outbox.remove(id);
          sent += 1;
          try {
            await afterSubmit?.call(item['clientId'] as String?, answers);
          } on Object {
            // La ficha del cliente se actualiza la próxima vez que se guarde.
          }
        } on Object catch (error) {
          if (_isOffline(error)) return await report();
          await outbox.markError(id, ApiError.fromAny(error).message);
          failed += 1;
        }
      }
      return await report();
    } finally {
      _syncing = false;
    }
  }

  @override
  Future<void> prefetch() async {
    try {
      await templates();
      final all = await list();
      final active = all.where((s) => s.isActive).take(80).toList();
      for (var i = 0; i < active.length; i += 5) {
        await Future.wait([
          for (final survey in active.skip(i).take(5)) ...[
            retrieve(survey.id),
            responses(surveyId: survey.id),
          ],
        ]);
      }
    } on Object {
      // Sin conexión se queda con lo último que se bajó.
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
      final rows = await _rowsCached(
        'lev/resp/${surveyId ?? ''}/${clientId ?? ''}',
        () => _all('/api/surveys/responses/', {
          if (surveyId != null) 'survey': surveyId,
          if (clientId != null) 'client': clientId,
        }),
      );
      return await _withPending(
        rows.map(LevantamientoRespuesta.fromJson).toList(),
        surveyId: surveyId,
        clientId: clientId,
      );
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
