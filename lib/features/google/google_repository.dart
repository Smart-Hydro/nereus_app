import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/providers.dart';

@immutable
class GoogleStatus {
  const GoogleStatus({
    required this.configured,
    required this.connected,
    this.email,
  });

  factory GoogleStatus.fromJson(Map<String, dynamic> json) => GoogleStatus(
    configured: json['configured'] == true,
    connected: json['connected'] == true,
    email: json['email'] as String?,
  );

  final bool configured;
  final bool connected;
  final String? email;
}

/// Conexión del usuario con su propia cuenta de Google (Gmail, Calendar, Drive).
class GoogleRepository {
  GoogleRepository({required Dio dio}) : _dio = dio;

  final Dio _dio;

  Never _rethrow(Object error, StackTrace stack) =>
      throw ApiError.fromAny(error, stack);

  Future<GoogleStatus> status() async {
    try {
      final r = await _dio.get<Map<String, dynamic>>(
        '/api/accounts/google/status/',
      );
      return GoogleStatus.fromJson(r.data ?? const {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// URL de Google para autorizar; al terminar vuelve a [redirectUri].
  Future<String> connectUrl(String redirectUri) async {
    try {
      final r = await _dio.post<Map<String, dynamic>>(
        '/api/accounts/google/connect/',
        data: {'redirect_uri': redirectUri},
      );
      return '${r.data?['url'] ?? ''}';
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<String> finishConnect({
    required String code,
    required String state,
    required String redirectUri,
  }) async {
    try {
      final r = await _dio.post<Map<String, dynamic>>(
        '/api/accounts/google/callback/',
        data: {'code': code, 'state': state, 'redirect_uri': redirectUri},
      );
      return '${r.data?['email'] ?? ''}';
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> disconnect() async {
    try {
      await _dio.post<dynamic>('/api/accounts/google/disconnect/');
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Envía un correo al prospecto desde el Gmail del usuario.
  Future<void> sendLeadEmail({
    required String leadId,
    required String to,
    required String subject,
    required String body,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/api/crm/leads/$leadId/send_email/',
        data: {'to': to, 'subject': subject, 'body': body},
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }
}

final googleRepositoryProvider = Provider<GoogleRepository>(
  (ref) => GoogleRepository(dio: ref.watch(dioProvider)),
);

final googleStatusProvider = FutureProvider.autoDispose<GoogleStatus>(
  (ref) => ref.watch(googleRepositoryProvider).status(),
);
