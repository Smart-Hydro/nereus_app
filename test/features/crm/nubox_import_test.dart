import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/providers/fichas_provider.dart';
import 'package:nereus_app/core/cache/read_cache.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/auth/domain/session_models.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/data/crm_repository.dart';
import 'package:nereus_app/features/crm/data/fixture_crm_repository.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/nubox_import.dart';
import 'package:nereus_app/features/crm/presentation/nubox_import_dialog.dart';
import 'package:nereus_app/features/crm/presentation/opportunity_quotes_panel.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

const _previewJson = <String, dynamic>{
  'parsed': {
    'nubox_number': '901',
    'client_name': 'CLIENTE DEMO S A',
    'client_rut': '11.111.111-1',
    'issue_date': '2026-12-10',
    'valid_until': '2027-01-11',
    'address': '',
    'commune': 'Ciudad Demo',
    'observations': 'Pago a 30 dias.',
    'lines': [
      {
        'position': 1,
        'title': 'Registro de obra',
        'code': 'COD127',
        'description': 'Registro en software.\nSegunda fila.',
        'quantity': '2',
        'unit': 'UNID',
        'unit_price': '353000',
        'discount_amount': '141200',
        'discount_percent': '20.00',
        'tax_indicator': 'AF',
        'is_exempt': false,
        'total': '564800',
      },
    ],
    'net_amount': '1162544',
    'exempt_amount': '0',
    'tax_amount': '220883',
    'tax_rate': '19',
    'total_amount': '1383427',
  },
  'client_suggestion': {
    'match': 'client',
    'client_id': 42,
    'name': 'Cliente Demo',
    'rut': '11111111-1',
    'commercial_status': 'CLIENT',
  },
  'warnings': [
    {'code': 'sum_mismatch', 'field': 'net_amount', 'message': 'No cuadra.'},
  ],
  'duplicate_of': null,
};

const _deal = OpportunityItem(
  id: 'opp-3',
  surveyId: 'sv-opp-3',
  title: 'Telemetría pozo norte',
  clientId: 'cli-1',
  clientName: 'APR Valle del Itata',
);

final _pdf = NuboxPdf(name: 'cotizacion_901.pdf', bytes: utf8.encode('%PDF'));

void main() {
  group('modelo', () {
    test('lee la vista previa del API', () {
      final preview = NuboxPreview.fromJson(_previewJson);
      expect(preview.parsed.nuboxNumber, '901');
      expect(preview.parsed.lines.single.discountPercent, '20.00');
      expect(preview.parsed.lines.single.code, 'COD127');
      expect(preview.suggestion?.clientId, '42');
      expect(preview.warnings.single.code, 'sum_mismatch');
      expect(preview.duplicateOf, isNull);
    });

    test('sin match no hay cliente sugerido', () {
      final json = Map<String, dynamic>.of(_previewJson)
        ..['client_suggestion'] = const {'match': null}
        ..['duplicate_of'] = 'q-7';
      final preview = NuboxPreview.fromJson(json);
      expect(preview.suggestion, isNull);
      expect(preview.duplicateOf, 'q-7');
    });

    test('el payload lleva oportunidad, cliente y líneas', () {
      final line = NuboxPreview.fromJson(
        _previewJson,
      ).parsed.lines.single.copyWith(isExempt: true, code: '');
      final payload = NuboxImportDraft(
        opportunityId: 'opp-3',
        clientId: '42',
        nuboxNumber: '901',
        issueDate: '2026-12-10',
        lines: [line],
        totalAmount: '1383427',
      ).toPayload();
      expect(payload['opportunity_id'], 'opp-3');
      expect(payload['client_id'], 42);
      expect(payload['total_amount'], '1383427');
      expect(payload.containsKey('net_amount'), isFalse);
      expect(payload.containsKey('valid_until'), isFalse);
      final sent = (payload['lines'] as List).single as Map;
      expect(sent['is_exempt'], isTrue);
      expect(sent['tax_indicator'], 'EX');
      expect(sent['code'], isNull);
    });

    test('normaliza montos escritos a la chilena', () {
      expect(nuboxAmount('1.162.544'), '1162544');
      expect(nuboxAmount(r'$ 12,5'), '12.5');
      expect(nuboxAmount('20.00'), '20.00');
      expect(nuboxAmount('abc'), '');
      expect(nuboxAmount(''), '');
    });

    test('rechaza archivos que no son PDF o pesan más de 10 MB', () {
      expect(nuboxPdfProblem(_pdf), isNull);
      expect(
        nuboxPdfProblem(NuboxPdf(name: 'foto.png', bytes: _pdf.bytes)),
        contains('PDF'),
      );
      expect(
        nuboxPdfProblem(
          NuboxPdf(
            name: 'grande.pdf',
            bytes: List.filled(nuboxMaxBytes + 1, 0),
          ),
        ),
        contains('10 MB'),
      );
    });
  });

  group('repositorio', () {
    late _Capture capture;
    late CrmRepository repo;

    setUp(() {
      capture = _Capture();
      repo = CrmRepository(dio: Dio()..httpClientAdapter = capture);
    });

    test('la vista previa sube el PDF como multipart', () async {
      capture.body = _previewJson;
      final preview = await repo.nuboxPreview(_pdf);
      expect(capture.last?.method, 'POST');
      expect(capture.last?.path, '/api/sales/quotations/import-nubox/preview/');
      final form = capture.last?.data as FormData;
      expect(form.files.single.key, 'file');
      expect(form.files.single.value.filename, 'cotizacion_901.pdf');
      expect(preview.parsed.totalAmount, '1383427');
    });

    test('el alta manda el PDF y el payload como JSON', () async {
      capture.body = {
        'id': 'q-9',
        'order_number': 'B1-0009',
        'kilde_quote_status': 'sent',
        'source': 'nubox_pdf',
        'external_number': '901',
        'total_amount': '1383427',
      };
      final quote = await repo.importNubox(
        file: _pdf,
        draft: const NuboxImportDraft(
          opportunityId: 'opp-3',
          nuboxNumber: '901',
        ),
      );
      expect(capture.last?.path, '/api/sales/quotations/import-nubox/');
      final form = capture.last?.data as FormData;
      final payload = form.fields
          .firstWhere((field) => field.key == 'payload')
          .value;
      expect(jsonDecode(payload), containsPair('opportunity_id', 'opp-3'));
      expect(form.files.single.key, 'file');
      expect(quote.isNubox, isTrue);
      expect(quote.externalNumber, '901');
    });

    test('el PDF adjunto se pide como binario', () async {
      capture.body = '%PDF-1.4';
      final bytes = await repo.externalPdf('q-9');
      expect(capture.last?.path, '/api/sales/quotations/q-9/external-pdf/');
      expect(bytes, isNotEmpty);
    });
  });

  group('pantalla', () {
    Future<void> pumpPanel(WidgetTester tester, {Size? size}) async {
      tester.view.physicalSize = size ?? const Size(1366, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            readCacheProvider.overrideWithValue(ReadCache.memory()),
            crmRepositoryProvider.overrideWithValue(FixtureCrmRepository()),
            sessionProvider.overrideWith(_ExecSession.new),
            nuboxPdfPickerProvider.overrideWithValue(() async => _pdf),
            levantamientosProvider.overrideWith(
              (ref) async => const [
                Levantamiento(id: 'sv-opp-3', title: 'L', isCompleted: true),
              ],
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(
              body: SingleChildScrollView(
                child: OpportunityQuotesPanel(deal: _deal, canWrite: false),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> toSave(WidgetTester tester) async {
      await tester.scrollUntilVisible(
        find.text('Guardar cotización'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(Dialog),
              matching: find.byType(Scrollable),
            )
            .first,
      );
    }

    Future<void> openReview(WidgetTester tester) async {
      await tester.tap(find.text('Subir cotización (PDF)'));
      await tester.pumpAndSettle();
    }

    testWidgets('todos ven el botón, aunque no puedan crear nativas', (
      tester,
    ) async {
      await pumpPanel(tester);
      expect(find.text('Subir cotización (PDF)'), findsOneWidget);
      expect(find.text('Crear cotización'), findsNothing);
    });

    testWidgets('sube, revisa y guarda la cotización de Nubox', (tester) async {
      await pumpPanel(tester);
      await openReview(tester);
      expect(find.text('Revisar cotización de Nubox'), findsOneWidget);
      expect(find.byKey(const Key('nubox-warnings')), findsOneWidget);
      expect(find.byKey(const Key('nubox-duplicate')), findsNothing);
      expect(find.widgetWithText(TextField, '901'), findsOneWidget);
      expect(find.text('Registro de obra'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Pago a 30 días.'),
        'Pago a 45 días.',
      );
      final save = find.text('Guardar cotización');
      await toSave(tester);
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(find.text('Cotización guardada'), findsOneWidget);
      expect(find.textContaining('Nubox N° 901'), findsWidgets);
      await tester.tap(find.text('Listo'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('PDF de Nubox'), findsOneWidget);
    });

    testWidgets('un número ya importado avisa y no deja guardar', (
      tester,
    ) async {
      await pumpPanel(tester);
      await openReview(tester);
      final save = find.text('Guardar cotización');
      await toSave(tester);
      await tester.tap(save);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Listo'));
      await tester.pumpAndSettle();

      await openReview(tester);
      expect(find.byKey(const Key('nubox-duplicate')), findsOneWidget);
      await toSave(tester);
      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Guardar cotización'),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('sin oportunidad permite elegir cliente y oportunidad', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1366, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final crm = FixtureCrmRepository();
      final preview = await crm.nuboxPreview(_pdf);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            readCacheProvider.overrideWithValue(ReadCache.memory()),
            crmRepositoryProvider.overrideWithValue(crm),
            sessionProvider.overrideWith(_ExecSession.new),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: ElevatedButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => Dialog(
                        child: SizedBox(
                          width: 760,
                          height: 700,
                          child: NuboxImportReview(
                            file: _pdf,
                            preview: preview,
                          ),
                        ),
                      ),
                    ),
                    child: const Text('Abrir'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('nubox-client')), findsOneWidget);
      expect(find.byKey(const Key('nubox-opportunity')), findsOneWidget);

      await tester.tap(find.byKey(const Key('nubox-opportunity')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ampliación 18 puntos de captación').last);
      await tester.pumpAndSettle();

      final save = find.text('Guardar cotización');
      await tester.scrollUntilVisible(
        save,
        300,
        scrollable: find
            .descendant(
              of: find.byType(Dialog),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(save);
      await tester.pumpAndSettle();

      final quotes = await crm.quotations();
      expect(quotes.first.opportunityId, 'opp-1');
    });

    testWidgets('en el teléfono la revisión entra sin desbordes', (
      tester,
    ) async {
      await pumpPanel(tester, size: const Size(390, 844));
      await openReview(tester);
      expect(find.text('Revisar cotización de Nubox'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

class _ExecSession extends Session {
  @override
  FutureOr<AuthSession> build() => const AuthSession(
    token: 't',
    branchId: '1',
    enabledApps: ['customers', 'sales'],
    branches: [BranchAssignment(branchId: 1, roleCode: 'KILDE_SALES_REP')],
  );
}

class _Capture implements HttpClientAdapter {
  RequestOptions? last;
  Object body = const <String, dynamic>{};

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    last = options;
    if (body is String) {
      return ResponseBody.fromBytes(utf8.encode(body as String), 200);
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}
