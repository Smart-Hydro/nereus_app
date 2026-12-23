import 'package:dio/dio.dart';
import 'package:nereus_app/core/debug/nereus_log.dart';

class ApiError implements Exception {
  const ApiError({
    required this.message,
    this.statusCode,
    this.fields = const {},
    this.isNetwork = false,
    this.code,
    this.pendingTasks = const [],
  });

  static const genericMessage = 'No pudimos cargar los datos.';
  static const networkMessage =
      'No hay conexión. Revisa tu red e intenta de nuevo.';

  final String message;
  final int? statusCode;
  final Map<String, List<String>> fields;
  final bool isNetwork;

  /// Código de negocio de la API (p. ej. `stage_tasks_pending`).
  final String? code;

  /// Descripciones de las tareas que bloquean el avance de etapa.
  final List<String> pendingTasks;

  factory ApiError.fromAny(Object error, [StackTrace? stack]) {
    if (error is ApiError) return error;
    if (error is DioException) return ApiError.fromDio(error);
    nereusLog('ApiError.parse', error, stack);
    return const ApiError(message: genericMessage);
  }

  factory ApiError.fromDio(DioException error) {
    final status = error.response?.statusCode;
    final data = error.response?.data;
    final isClientError = status != null && status >= 400 && status < 500;
    if (isClientError && data is Map) {
      // Cotizaciones Kilde: el API responde solo el estado del descuento o la
      // lista de consultas bloqueantes; se explican con palabras.
      if (data['code'] == 'stage_tasks_pending') {
        return ApiError(
          message: '${data['detail']}',
          statusCode: status,
          code: 'stage_tasks_pending',
          pendingTasks: [
            for (final t
                in (data['pending_tasks'] as List<dynamic>? ?? const []))
              if (t is Map) '${t['description'] ?? ''}',
          ],
        );
      }
      final discount = data['discount_approval_status'];
      if (discount is String && discount.isNotEmpty) {
        return ApiError(
          message: discount == 'rejected'
              ? 'El Líder de Ventas rechazó el descuento de esta cotización. '
                    'Crea una versión nueva con otro descuento.'
              : 'El descuento de esta cotización está pendiente de '
                    'aprobación del Líder de Ventas. Pídele que lo apruebe '
                    'y vuelve a intentarlo.',
          statusCode: status,
        );
      }
      final rfis = data['rfis'];
      if (rfis is List && rfis.isNotEmpty) {
        final numbers = [
          for (final rfi in rfis)
            if (rfi is Map && '${rfi['number'] ?? ''}'.isNotEmpty)
              '${rfi['number']}',
        ];
        return ApiError(
          message:
              'Hay consultas bloqueantes sin responder'
              '${numbers.isEmpty ? '' : ' (${numbers.join(', ')})'}. '
              'Respóndelas o ciérralas y vuelve a intentarlo.',
          statusCode: status,
        );
      }
      // Código estable del API (p. ej. `google_not_connected`) para que la
      // pantalla ofrezca la salida correcta, como volver a conectar Google.
      final rawCode = data['code'];
      final code = rawCode is String && rawCode.isNotEmpty ? rawCode : null;
      final nonField =
          data['non_field_errors'] ?? data['detail'] ?? data['error'];
      if (nonField is List && nonField.isNotEmpty && nonField.first is! Map) {
        return ApiError(
          message: nonField.first.toString(),
          statusCode: status,
          code: code,
        );
      }
      if (nonField is String && nonField.isNotEmpty) {
        return ApiError(
          message: nonField,
          statusCode: status,
          code: code,
        );
      }
      final fields = <String, List<String>>{};
      for (final entry in data.entries) {
        final value = entry.value;
        if (value is List && value.isNotEmpty && value.first is String) {
          fields[entry.key.toString()] = value
              .map((e) => e.toString())
              .toList();
        } else if (value is String) {
          fields[entry.key.toString()] = [value];
        }
      }
      if (fields.isNotEmpty) {
        return ApiError(
          message: fields.values.first.first,
          statusCode: status,
          fields: fields,
        );
      }
    }
    if (error.response != null) {
      if (status != null && status >= 200 && status < 300) {
        nereusLog('ApiError.fromDio.parse', error);
        return const ApiError(message: genericMessage);
      }
      return ApiError(
        message: 'El servidor rechazó la solicitud.',
        statusCode: status,
      );
    }
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return const ApiError(
          message: networkMessage,
          isNetwork: true,
        );
      case DioExceptionType.cancel:
        return const ApiError(message: 'La solicitud se canceló.');
      case DioExceptionType.badCertificate:
        return const ApiError(
          message: 'No pudimos validar la conexión segura.',
        );
      case DioExceptionType.badResponse:
      case DioExceptionType.unknown:
      case DioExceptionType.transformTimeout:
        nereusLog('ApiError.fromDio', error);
        return const ApiError(message: genericMessage);
    }
  }

  @override
  String toString() => message;
}

String userFacingErrorMessage(Object error) {
  if (error is ApiError) return error.message;
  nereusLog('ui', error);
  return ApiError.genericMessage;
}

bool isNetworkFailure(Object error) => error is ApiError && error.isNetwork;
