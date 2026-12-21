import 'package:dio/dio.dart';
import 'package:nereus_app/core/json_util.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/features/crm/domain/lead_records.dart';

/// Resultado de copiar una nota a Google Keep.
class KeepOutcome {
  const KeepOutcome({this.created = false, this.url = '', this.error = ''});

  factory KeepOutcome.fromJson(Map<String, dynamic> json) => KeepOutcome(
    created: json['created'] == true,
    url: asString(json['url']),
    error: asString(json['error']),
  );

  final bool created;
  final String url;
  final String error;
}

/// Cierre de requerimientos, notas, archivos y mapa de prospectos.
class LeadRecordsRepository {
  LeadRecordsRepository({required Dio dio}) : _dio = dio;

  final Dio _dio;

  static const _base = '/api/crm/leads';

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on Object catch (error, stack) {
      throw ApiError.fromAny(error, stack);
    }
  }

  Future<void> closeRequirement({
    required String leadId,
    required String requirementId,
    required String result,
    required String reason,
  }) => _guard(
    () => _dio.post<dynamic>(
      '$_base/$leadId/requirements/$requirementId/close/',
      data: {'close_result': result, 'close_reason': reason},
    ),
  );

  Future<void> reopenRequirement({
    required String leadId,
    required String requirementId,
  }) => _guard(
    () => _dio.post<dynamic>(
      '$_base/$leadId/requirements/$requirementId/reopen/',
    ),
  );

  Future<List<Map<String, dynamic>>> _all(String path) async {
    final rows = <Map<String, dynamic>>[];
    for (var page = 1; ; page++) {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: {'page': page, 'page_size': 100},
      );
      final data = response.data;
      final results = asResults(data);
      rows.addAll(results);
      if (results.isEmpty || data is! Map || data['next'] == null) break;
    }
    return rows;
  }

  Future<List<LeadNoteItem>> notes(String leadId) => _guard(
    () async => [
      for (final row in await _all('$_base/$leadId/notes/'))
        LeadNoteItem.fromJson(row),
    ],
  );

  Future<void> createNote(String leadId, String body, {bool pinned = false}) =>
      _guard(
        () => _dio.post<dynamic>(
          '$_base/$leadId/notes/',
          data: {'body': body, 'pinned': pinned},
        ),
      );

  /// Crea la nota y la copia a Google Keep. La nota queda en Nereus aunque
  /// Keep no esté disponible; el resultado dice qué pasó con la copia.
  Future<KeepOutcome> createNoteWithKeep(String leadId, String body) =>
      _guard(() async {
        final response = await _dio.post<Map<String, dynamic>>(
          '$_base/$leadId/notes/',
          data: {'body': body, 'pinned': false, 'keep': true},
        );
        return KeepOutcome.fromJson(
          (response.data?['keep'] as Map<String, dynamic>?) ?? const {},
        );
      });

  Future<void> updateNote(
    String leadId,
    String noteId, {
    String? body,
    bool? pinned,
  }) => _guard(
    () => _dio.patch<dynamic>(
      '$_base/$leadId/notes/$noteId/',
      data: {
        if (body != null) 'body': body,
        if (pinned != null) 'pinned': pinned,
      },
    ),
  );

  Future<void> deleteNote(String leadId, String noteId) =>
      _guard(() => _dio.delete<dynamic>('$_base/$leadId/notes/$noteId/'));

  String _filesPath(LeadFileParent parent) {
    final lead = '$_base/${parent.leadId}';
    if (parent.requirementId != null) {
      return '$lead/requirements/${parent.requirementId}/attachments/';
    }
    if (parent.noteId != null) {
      return '$lead/notes/${parent.noteId}/attachments/';
    }
    return '$lead/attachments/';
  }

  Future<List<LeadFileItem>> files(LeadFileParent parent) => _guard(
    () async => [
      for (final row in await _all(_filesPath(parent)))
        LeadFileItem.fromJson(row),
    ],
  );

  Future<void> uploadFile(
    LeadFileParent parent, {
    required List<int> bytes,
    required String filename,
    String name = '',
    String description = '',
    List<String> tags = const [],
  }) async {
    try {
      await _dio.post<dynamic>(
        _filesPath(parent),
        data: FormData.fromMap({
          'file': MultipartFile.fromBytes(bytes, filename: filename),
          'name': name,
          'description': description,
          'tags': tags.join(','),
        }),
      );
    } on DioException catch (error) {
      // El middleware de archivos responde 400 en texto plano.
      final data = error.response?.data;
      final text = data is String ? data.trim() : '';
      if (error.response?.statusCode == 400 &&
          text.isNotEmpty &&
          text.length <= 200 &&
          !text.startsWith('<')) {
        throw ApiError(message: text, statusCode: 400);
      }
      throw ApiError.fromDio(error);
    }
  }

  Future<List<int>> download(LeadFileItem file) => _guard(() async {
    final response = await _dio.get<List<int>>(
      '$_base/${file.leadId}/attachments/${file.id}/download/',
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = response.data;
    if (bytes == null || bytes.isEmpty) {
      throw const ApiError(message: 'El archivo vino vacío.');
    }
    return bytes;
  });

  Future<void> updateFile(
    LeadFileItem file, {
    required String name,
    required String description,
    required List<String> tags,
  }) => _guard(
    () => _dio.patch<dynamic>(
      '$_base/${file.leadId}/attachments/${file.id}/',
      data: {'name': name, 'description': description, 'tags': tags},
    ),
  );

  Future<void> deleteFile(LeadFileItem file) => _guard(
    () => _dio.delete<dynamic>('$_base/${file.leadId}/attachments/${file.id}/'),
  );

  Future<LeadFilePage> searchFiles({
    String q = '',
    String tag = '',
    String? leadId,
    int page = 1,
  }) => _guard(() async {
    final response = await _dio.get<dynamic>(
      '$_base/attachments/',
      queryParameters: {
        'page': page,
        if (q.isNotEmpty) 'q': q,
        if (tag.isNotEmpty) 'tag': tag,
        if (leadId != null) 'lead_id': leadId,
      },
    );
    final data = response.data;
    return (
      items: asResults(data).map(LeadFileItem.fromJson).toList(),
      hasMore: data is Map && data['next'] != null,
    );
  });

  Future<List<LeadTagCount>> fileTags() => _guard(() async {
    final response = await _dio.get<dynamic>('$_base/attachment_tags/');
    return [
      for (final row in asResults(response.data))
        (tag: asString(row['tag']), count: asInt(row['count'])),
    ];
  });

  Future<List<RegionSummary>> byRegion({String? from, String? to}) =>
      _guard(() async {
        final response = await _dio.get<dynamic>(
          '$_base/by_region/',
          queryParameters: {
            if (from != null) 'created_from': from,
            if (to != null) 'created_to': to,
          },
        );
        return asResults(response.data).map(RegionSummary.fromJson).toList();
      });
}
