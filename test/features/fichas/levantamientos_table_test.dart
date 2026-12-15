import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/network/session_controller.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/features/crm/data/crm_repository.dart';
import 'package:nereus_app/features/crm/data/lead_company_repository.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/customers/data/customers_repository.dart';
import 'package:nereus_app/features/fichas/data/yggdra_levantamiento_repository.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/domain/kilde_form.dart';
import 'package:nereus_app/features/fichas/domain/levantamiento_filters.dart';
import 'package:nereus_app/features/fichas/presentation/levantamientos_screen.dart';

void main() {
  const rows = [
    Levantamiento(
      id: 'a',
      title: 'A',
      clientId: '1',
      clientName: 'Uno',
      plantId: 'p1',
      plantName: 'Norte',
      isCompleted: true,
    ),
    Levantamiento(
      id: 'b',
      title: 'B',
      clientId: '1',
      clientName: 'Uno',
      plantId: 'p2',
      plantName: 'Sur',
    ),
    Levantamiento(id: 'c', title: 'C', isCompleted: true),
  ];

  test('cada levantamiento cae en una sola pestaña', () {
    List<String> ids(LevantamientoTab tab) =>
        rows.where(tab.accepts).map((row) => row.id).toList();
    expect(ids(LevantamientoTab.completed), ['a']);
    expect(ids(LevantamientoTab.incomplete), ['b']);
    expect(ids(LevantamientoTab.unassigned), ['c']);
  });

  test('el contacto sale de la respuesta más reciente y filtra en cascada', () {
    final contacts = contactsBySurvey([
      LevantamientoRespuesta(
        id: '1',
        surveyId: 'a',
        contact: 'Antigua',
        createdAt: DateTime(2026),
      ),
      LevantamientoRespuesta(
        id: '2',
        surveyId: 'a',
        contact: 'Marta',
        createdAt: DateTime(2026, 2),
      ),
    ]);
    expect(contacts, {'a': 'Marta'});
    const south = LevantamientoFilter(clientId: '1', plantId: 'p2');
    expect(levantamientoOptions(rows, south, contacts).contacts, isEmpty);
    const one = LevantamientoFilter(clientId: '1');
    final options = levantamientoOptions(rows, one, contacts);
    expect(options.plants.values, ['Norte', 'Sur']);
    expect(options.contacts, ['Marta']);
  });

  test('el formulario oficial tiene 5 grupos y los datos que usa Strøm', () {
    expect(kildeFormQuestions.map((q) => q.group).toSet(), hasLength(5));
    final ids = kildeFormQuestions.map((q) => q.id).toList();
    expect(ids.toSet(), hasLength(ids.length));
    expect(
      ids,
      containsAll(['pozo', 'caudal', 'profundidad', 'energia', 'conectividad']),
    );
    final copy = LevantamientoQuestion.fromJson(
      kildeFormQuestions.first.toJson(),
    );
    expect(copy.group, '1. Información del levantamiento');
  });

  test('el formulario oficial sigue la planilla de levantamiento', () {
    expect(kildeFormQuestions, hasLength(39));
    final required = {
      for (final q in kildeFormQuestions)
        if (q.required) q.id,
    };
    expect(required, {
      'pozo',
      'caudal',
      'profundidad',
      'energia',
      'conectividad',
    });
    final tipo = kildeFormQuestions.firstWhere((q) => q.id == 'punto_tipo');
    expect(tipo.options, ['Pozo', 'Puntera', 'Noria', 'Superficial']);
    final red = kildeFormQuestions.firstWhere((q) => q.id == 'conectividad');
    expect(red.type, LevantamientoQuestionType.multiselect);
    expect(red.options, ['2G', '3G', '4G', '5G', 'Ethernet', 'Otro']);
  });

  group('API', () {
    late List<RequestOptions> sent;
    late Dio dio;
    late Response<dynamic> Function(RequestOptions options) reply;

    setUp(() {
      sent = [];
      reply = (options) => Response(
        requestOptions: options,
        statusCode: 201,
        data: <String, dynamic>{'id': 'x', 'title': 'x'},
      );
      dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              sent.add(options);
              final response = reply(options);
              if ((response.statusCode ?? 0) < 400) {
                return handler.resolve(response);
              }
              handler.reject(
                DioException.badResponse(
                  statusCode: response.statusCode!,
                  requestOptions: options,
                  response: response,
                ),
              );
            },
          ),
        );
    });

    test('publicar envía empresa, planta y línea', () async {
      await YggdraLevantamientoRepository(dio: dio).publish(
        title: 'Pozo',
        questions: const [],
        clientId: '7',
        plantId: 'p1',
        businessLineId: 'bl',
      );
      final body = sent.single.data as Map;
      expect(body['client'], 7);
      expect(body['plant'], 'p1');
      expect(body['business_line'], 'bl');
    });

    test('crear empresa envía la sucursal de la sesión', () async {
      final session = SessionController()..update(branchId: '3');
      await LeadCompanyRepository(
        dio: dio,
        session: session,
      ).createProspect(name: 'Uno');
      await CustomersRepository(
        dio: dio,
        session: session,
      ).create({'name': 'Dos'});
      expect(sent.map((item) => (item.data as Map)['branch']), [3, 3]);
    });

    test('el listado recorre todas las páginas', () async {
      reply = (options) {
        final page = options.queryParameters['page'] ?? 1;
        return Response(
          requestOptions: options,
          statusCode: 200,
          data: {
            'next': page == 1 ? 'otra' : null,
            'results': [
              <String, dynamic>{'id': 's$page', 'title': 't'},
            ],
          },
        );
      };
      final list = await YggdraLevantamientoRepository(dio: dio).list();
      expect(list.map((row) => row.id), ['s1', 's2']);
    });

    test('borrar levantamiento hace DELETE de la encuesta', () async {
      reply = (options) => Response(
        requestOptions: options,
        statusCode: 204,
      );
      await YggdraLevantamientoRepository(dio: dio).delete('s1');
      expect(sent.single.method, 'DELETE');
      expect(sent.single.path, '/api/surveys/surveys/s1/');
    });

    test('eliminar plantilla hace DELETE de la plantilla', () async {
      reply = (options) => Response(
        requestOptions: options,
        statusCode: 204,
      );
      await YggdraLevantamientoRepository(dio: dio).deleteTemplate('t1');
      expect(sent.single.method, 'DELETE');
      expect(sent.single.path, '/api/surveys/templates/t1/');
    });

    QuoteDraft draft({String? surveyId}) => QuoteDraft(
      clientId: '7',
      clientName: 'Uno',
      glosa: 'Telemetría',
      quantity: 1,
      unitPrice: 1000,
      surveyId: surveyId,
      opportunityId: 'o1',
      businessLineId: 'bl',
    );

    test('cotizar envía el levantamiento solo cuando corresponde', () async {
      final repo = CrmRepository(dio: dio);
      await repo.createQuotation(draft(surveyId: 's1'));
      await repo.createQuotation(draft());
      final body = sent.first.data as Map;
      expect(body['survey_id'], 's1');
      expect(body['client_id'], 7);
      expect(body['opportunity_id'], 'o1');
      expect(body['business_line'], 'bl');
      expect((sent.last.data as Map).containsKey('survey_id'), isFalse);
    });

    test('muestra el motivo cuando ya hay una cotización', () {
      reply = (options) => Response(
        requestOptions: options,
        statusCode: 400,
        data: <String, dynamic>{
          'survey_id': 'El levantamiento ya tiene una cotización.',
        },
      );
      expect(
        CrmRepository(dio: dio).createQuotation(draft(surveyId: 's1')),
        throwsA(
          isA<ApiError>().having(
            (error) => error.message,
            'message',
            'El levantamiento ya tiene una cotización.',
          ),
        ),
      );
    });
  });

  testWidgets('cotizar cambia el botón por el enlace', (tester) async {
    tester.view.physicalSize = const Size(1600, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [dataModeProvider.overrideWithValue(NereusDataMode.fixture)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: LevantamientosScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final create = find.widgetWithText(FilledButton, 'Crear cotización');
    expect(find.text('Completados (2)'), findsOneWidget);
    expect(find.text('Ver cotización'), findsOneWidget);
    expect(tester.widget<FilledButton>(create).enabled, isTrue);

    await tester.tap(find.text('Incompletos (1)'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(create).enabled, isFalse);
    await tester.tap(find.text('Completados (2)'));
    await tester.pumpAndSettle();

    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(
      find.text('Agrícola Santa Rosa SpA · Planta Chillán'),
      findsOneWidget,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Qué se cotiza'),
      'Telemetría de pozo',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Precio unitario'),
      '1500000',
    );
    final submit = find.descendant(
      of: find.byType(Dialog),
      matching: find.text('Crear cotización'),
    );
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsNothing);
    expect(create, findsNothing);
    expect(find.text('Ver cotización'), findsNWidgets(2));
    final quotes = await container.read(crmRepositoryProvider).quotations();
    expect(quotes.first.observation, 'Telemetría de pozo');
  });
}
