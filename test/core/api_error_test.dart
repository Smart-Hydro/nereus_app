import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/network/api_error.dart';

void main() {
  test('el código estable del API llega al error (detail y error)', () {
    ApiError parse(Map<String, dynamic> data) => ApiError.fromDio(
      DioException(
        requestOptions: RequestOptions(path: '/x'),
        type: DioExceptionType.badResponse,
        response: Response<Map<String, dynamic>>(
          requestOptions: RequestOptions(path: '/x'),
          statusCode: 409,
          data: data,
        ),
      ),
    );
    final detail = parse({
      'detail': 'Tu conexión con Google venció.',
      'code': 'google_not_connected',
    });
    expect(detail.code, 'google_not_connected');
    expect(detail.message, 'Tu conexión con Google venció.');
    expect(
      parse({'error': 'x', 'code': 'access_pending'}).code,
      'access_pending',
    );
    expect(parse({'detail': 'sin código'}).code, isNull);
  });

  test('connection errors show a network message', () {
    final error = ApiError.fromDio(
      DioException(
        requestOptions: RequestOptions(path: '/x'),
        type: DioExceptionType.connectionError,
      ),
    );
    expect(error.message, contains('conexión'));
  });

  test('list of maps on HTTP 200 is not a user-facing field error', () {
    final error = ApiError.fromDio(
      DioException(
        requestOptions: RequestOptions(path: '/overview'),
        type: DioExceptionType.unknown,
        response: Response<Map<String, dynamic>>(
          requestOptions: RequestOptions(path: '/overview'),
          statusCode: 200,
          data: const {
            'projects': [
              {'id': 41, 'name': 'Agricola Nahuen · Agricola Nahuen'},
            ],
          },
        ),
      ),
    );
    expect(error.message, ApiError.genericMessage);
    expect(userFacingErrorMessage(error), isNot(contains('id: 41')));
  });

  test('parse errors are generic and not network', () {
    final error = ApiError.fromAny(TypeError(), StackTrace.current);
    expect(error.message, ApiError.genericMessage);
    expect(error.isNetwork, isFalse);
    expect(userFacingErrorMessage(TypeError()), ApiError.genericMessage);
    expect(isNetworkFailure(error), isFalse);
  });

  test('server body wins over generic network copy', () {
    final error = ApiError.fromDio(
      DioException(
        requestOptions: RequestOptions(path: '/x'),
        type: DioExceptionType.badResponse,
        response: Response<Map<String, dynamic>>(
          requestOptions: RequestOptions(path: '/x'),
          statusCode: 400,
          data: const {'detail': 'Credenciales Invalidas'},
        ),
      ),
    );
    expect(error.message, 'Credenciales Invalidas');
    expect(error.statusCode, 400);
  });

  DioException quoteFailure(int code, Map<String, dynamic> body) =>
      DioException(
        requestOptions: RequestOptions(path: '/send'),
        type: DioExceptionType.badResponse,
        response: Response<Map<String, dynamic>>(
          requestOptions: RequestOptions(path: '/send'),
          statusCode: code,
          data: body,
        ),
      );

  test('un descuento pendiente se explica con palabras', () {
    final error = ApiError.fromDio(
      quoteFailure(400, {'discount_approval_status': 'pending'}),
    );
    expect(error.message, contains('pendiente de aprobación'));
    final rejected = ApiError.fromDio(
      quoteFailure(400, {'discount_approval_status': 'rejected'}),
    );
    expect(rejected.message, contains('rechazó el descuento'));
  });

  test('las consultas bloqueantes listan su número', () {
    final error = ApiError.fromDio(
      quoteFailure(409, {
        'rfis': [
          {'id': '1', 'number': 'RFI-14', 'question': '¿Energía?'},
        ],
      }),
    );
    expect(error.message, contains('RFI-14'));
  });
}
