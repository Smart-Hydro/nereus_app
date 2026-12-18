import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/data/crm_repository.dart';

void main() {
  test('trae todas las páginas de prospectos', () async {
    final adapter = _Pages();
    final repo = CrmRepository(dio: Dio()..httpClientAdapter = adapter);

    final leads = await repo.leads();

    expect(adapter.pages, [1, 2]);
    expect(leads.map((lead) => lead.id), ['l1', 'l2']);
  });
}

class _Pages implements HttpClientAdapter {
  final pages = <int>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final page = options.queryParameters['page'] as int;
    pages.add(page);
    return ResponseBody.fromString(
      jsonEncode({
        'next': page == 1 ? 'page-2' : null,
        'results': [
          {'id': 'l$page', 'first_name': 'Ana'},
        ],
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
