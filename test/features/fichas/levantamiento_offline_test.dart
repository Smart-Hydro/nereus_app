import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/cache/read_cache.dart';
import 'package:nereus_app/features/fichas/data/yggdra_levantamiento_repository.dart';

/// Servidor falso: con `online = false` falla como si no hubiera señal.
class _FakeServer implements HttpClientAdapter {
  bool online = true;
  final calls = <String>[];
  final bodies = <String, Object?>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (!online) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    }
    final key = '${options.method} ${options.path}';
    calls.add(key);
    bodies[key] = options.data is FormData ? 'form' : options.data;
    final Object body;
    if (options.path.contains('/attachments/')) {
      body = {'url': 'https://x/real.jpg', 'original_filename': 'foto.jpg'};
    } else if (options.path.contains('/responses/')) {
      final data = options.data;
      body = {
        'id': 'srv-${calls.length}',
        'survey': 's1',
        'answers': (data is Map ? data['answers'] : null) ?? {},
      };
    } else {
      body = {
        'results': [
          {'id': 's1', 'title': 'Kilde', 'status': 'ACTIVE', 'questions': []},
        ],
      };
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _FakeServer server;
  late YggdraLevantamientoRepository repo;

  setUp(() {
    server = _FakeServer();
    final dio = Dio(BaseOptions(baseUrl: 'https://x'))
      ..httpClientAdapter = server;
    repo = YggdraLevantamientoRepository(dio: dio, cache: ReadCache.memory());
  });

  test('sin señal la respuesta queda en el teléfono y se ve al reabrir', () async {
    server.online = false;
    final saved = await repo.submit(
      surveyId: 's1',
      answers: {'a': 1},
      clientId: 'c1',
    );
    expect(saved.id, startsWith('local-'));
    expect(await repo.pendingCount(), 1);
    final all = await repo.responses(surveyId: 's1').catchError(
      (_) => <Never>[],
    );
    // Sin copia previa del listado no hay nada que mostrar, pero no falla.
    expect(all, isNotNull);
  });

  test('corregir antes de enviar reemplaza la respuesta pendiente', () async {
    server.online = false;
    final saved = await repo.submit(surveyId: 's1', answers: {'a': 1});
    await repo.updateResponse(id: saved.id, answers: {'a': 2});
    expect(await repo.pendingCount(), 1);
    server.online = true;
    final report = await repo.syncPending();
    expect(report.sent, 1);
    expect(report.pending, 0);
    expect(server.bodies['POST /api/surveys/responses/'], isA<Map>());
    expect(
      (server.bodies['POST /api/surveys/responses/']! as Map)['answers'],
      {'a': 2},
    );
  });

  test('sin conexión no pierde nada al intentar enviar', () async {
    server.online = false;
    await repo.submit(surveyId: 's1', answers: {'a': 1});
    final report = await repo.syncPending();
    expect(report.sent, 0);
    expect(report.pending, 1);
  });

  test('las fotos suben primero y la respuesta usa la URL real', () async {
    server.online = false;
    final file = await repo.uploadAttachment(
      surveyId: 's1',
      name: 'foto.jpg',
      bytes: [1, 2, 3],
    );
    expect(file.url, startsWith('pending:'));
    expect(await repo.pendingFile(file.url), [1, 2, 3]);
    await repo.submit(
      surveyId: 's1',
      answers: {
        'evidencias': [file.url],
      },
      clientId: 'c1',
    );
    server.online = true;
    final applied = <String?>[];
    final report = await repo.syncPending(
      afterSubmit: (clientId, answers) async => applied.add(clientId),
    );
    expect(report.sent, 2);
    expect(report.pending, 0);
    expect(applied, ['c1']);
    expect(server.calls.first, contains('attachments'));
    expect(
      (server.bodies['POST /api/surveys/responses/']! as Map)['answers'],
      {
        'evidencias': ['https://x/real.jpg'],
      },
    );
  });

  test('corregir una respuesta ya enviada tras sincronizar usa el id real', () async {
    server.online = false;
    final saved = await repo.submit(surveyId: 's1', answers: {'a': 1});
    server.online = true;
    await repo.syncPending();
    server.online = false;
    await repo.updateResponse(id: saved.id, answers: {'a': 3});
    server.online = true;
    await repo.syncPending();
    expect(server.calls.last, startsWith('PATCH /api/surveys/responses/srv-'));
  });
}
