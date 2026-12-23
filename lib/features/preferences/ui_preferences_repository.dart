import 'package:dio/dio.dart';
import 'package:nereus_app/core/network/api_error.dart';

/// Preferencias visuales de la persona autenticada (`/api/accounts/ui-preferences/me/`).
class UiPreferencesRepository {
  UiPreferencesRepository({required Dio dio}) : _dio = dio;

  static const path = '/api/accounts/ui-preferences/me/';

  final Dio _dio;

  Never _rethrow(Object error, StackTrace stack) =>
      throw ApiError.fromAny(error, stack);

  Future<Map<String, Object?>> load() async {
    try {
      final r = await _dio.get<Map<String, dynamic>>(path);
      final values = (r.data ?? const {})['values'];
      if (values is! Map) return const {};
      return Map<String, Object?>.from(values);
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Guarda solo las claves indicadas; el servidor fusiona con lo demás.
  Future<Map<String, Object?>> save(Map<String, Object?> patch) async {
    try {
      final r = await _dio.patch<Map<String, dynamic>>(path, data: patch);
      final values = (r.data ?? const {})['values'];
      if (values is! Map) return patch;
      return Map<String, Object?>.from(values);
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }
}
