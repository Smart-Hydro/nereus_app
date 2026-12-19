import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/features/auth/domain/session_models.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/data/crm_repository.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/pipeline_fields.dart';
import 'package:nereus_app/features/crm/presentation/opportunity_form.dart';
import 'package:nereus_app/features/crm/presentation/deal_to_tech_meeting.dart';
import 'package:nereus_app/features/crm/presentation/client_po_dialog.dart';
import 'package:nereus_app/features/crm/presentation/opportunity_screen.dart';
import 'package:nereus_app/features/crm/presentation/pipeline_screen.dart';
import 'package:nereus_app/features/crm/presentation/prospectos_screen.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/providers/fichas_provider.dart';

void main() {
  Future<ProviderContainer> pump(
    WidgetTester tester,
    Widget screen, {
    String? completedSurveyOf,
  }) async {
    tester.view.physicalSize = const Size(1600, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        dataModeProvider.overrideWithValue(NereusDataMode.fixture),
        sessionProvider.overrideWith(_AdminSession.new),
        if (completedSurveyOf != null)
          levantamientosProvider.overrideWith(
            (ref) async => [
              Levantamiento(
                id: 'sv-$completedSurveyOf',
                title: 'Levantamiento',
                isCompleted: true,
                opportunityId: completedSurveyOf,
              ),
            ],
          ),
      ],
    );
    addTearDown(container.dispose);
    if (completedSurveyOf != null) {
      await container
          .read(crmRepositoryProvider)
          .openLevantamiento(
            opportunityId: completedSurveyOf,
            title: 'Levantamiento',
          );
    }
    final router = GoRouter(
      routes: [GoRoute(path: '/', builder: (_, _) => screen)],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  test('los filtros combinan puntos, región y sector y ordenan', () {
    const items = [
      OpportunityItem(id: 'a', title: 'a', pointsCount: 2, region: 'NUBLE'),
      OpportunityItem(
        id: 'b',
        title: 'b',
        pointsCount: 9,
        region: 'NUBLE',
        sectorId: 's1',
        estimatedValue: 10,
      ),
      OpportunityItem(id: 'c', title: 'c', pointsCount: 5, region: 'MAULE'),
    ];
    List<String> ids(PipelineFilter filter) => [
      for (final item in filter.apply(items)) item.id,
    ];
    expect(ids(const PipelineFilter(minPoints: 3)), ['b', 'c']);
    expect(ids(const PipelineFilter(region: 'NUBLE')), ['a', 'b']);
    expect(ids(const PipelineFilter(sectorId: 's1')), ['b']);
    expect(ids(const PipelineFilter(sort: PipelineSort.points)), [
      'b',
      'c',
      'a',
    ]);
    expect(ids(const PipelineFilter(sort: PipelineSort.value)).first, 'b');
  });

  test('puntos, región y sector viajan al crear la oportunidad', () async {
    final capture = _Capture();
    final repo = CrmRepository(dio: Dio()..httpClientAdapter = capture);
    await repo.createOpportunity(
      title: 'Pozo',
      stageId: 'st',
      leadId: 'lead-1',
      extras: const OpportunityExtras(points: 4, region: 'NUBLE'),
    );
    final data = Map<String, dynamic>.from(capture.last!.data as Map);
    expect(data['points_count'], 4);
    expect(data['location'], 'NUBLE');
    expect(data.containsKey('sector'), isTrue);
    expect(data['lead'], 'lead-1');
  });

  testWidgets('Captación y sus oportunidades solo se ven al mostrar ocultas', (
    tester,
  ) async {
    final container = await pump(tester, const PipelineScreen());
    final repo = container.read(crmRepositoryProvider);
    final stages = await repo.stages();
    final hidden = stages.firstWhere((stage) => stage.name == 'Captación');
    await repo.createOpportunity(title: 'Deal oculto', stageId: hidden.id);
    container.invalidate(opportunitiesProvider());
    await tester.pumpAndSettle();

    expect(find.text('Captación'), findsNothing);
    expect(find.text('Deal oculto'), findsNothing);
    expect(find.text('Sin etapa asignada'), findsNothing);
    expect(find.text('Oportunidad'), findsNothing);

    await tester.tap(find.textContaining('Filtros'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Mostrar ocultas'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Deal oculto'),
      300,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
          )
          .last,
    );
    expect(find.text('Deal oculto'), findsOneWidget);
  });

  testWidgets('desde un prospecto se puede crear una oportunidad', (
    tester,
  ) async {
    final container = await pump(tester, const ProspectosScreen());
    final repo = container.read(crmRepositoryProvider);
    final before = (await repo.opportunities()).length;

    await tester.tap(find.text('Lista'));
    await tester.pumpAndSettle();
    // En la tabla la acción vive en el menú de la fila.
    await tester.tap(find.byTooltip('Acciones del prospecto').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crear oportunidad').first);
    await tester.pumpAndSettle();
    // El botón queda bajo el pliegue de la hoja.
    await tester.scrollUntilVisible(
      find.text('Crear'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(OpportunityForm),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Crear'));
    await tester.pumpAndSettle();

    final rows = await repo.opportunities();
    expect(rows.length, before + 1);
    expect(rows.first.leadId, isNotNull);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('cotizar desde el detalle deja la cotización enlazada', (
    tester,
  ) async {
    final container = await pump(
      tester,
      const OpportunityScreen(opportunityId: 'opp-2'),
      completedSurveyOf: 'opp-2',
    );
    final repo = container.read(crmRepositoryProvider);

    await tester.tap(find.text('Crear cotización').first);
    await tester.pumpAndSettle();
    final dialog = find.byType(Dialog);
    Finder field(String label) => find.descendant(
      of: dialog,
      matching: find.widgetWithText(TextField, label),
    );
    await tester.enterText(field('Qué se cotiza'), 'Sensor');
    await tester.enterText(field('Precio unitario'), '1000');
    await tester.tap(
      find.descendant(of: dialog, matching: find.text('Crear cotización')).last,
    );
    await tester.pumpAndSettle();

    final rows = await repo.quotations(opportunityId: 'opp-2');
    expect(rows.map((row) => row.observation), contains('Sensor'));
    expect(find.textContaining('COT-'), findsWidgets);
  });

  testWidgets('la cotización cambia de estado desde el detalle', (
    tester,
  ) async {
    final container = await pump(
      tester,
      const OpportunityScreen(opportunityId: 'opp-2'),
    );
    final repo = container.read(crmRepositoryProvider);

    Future<void> choose(String label) async {
      await tester.tap(find.byTooltip('Cambiar estado').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    // Con el descuento pendiente no se puede enviar, y la pantalla lo explica.
    await tester.tap(find.byTooltip('Cambiar estado').first);
    await tester.pumpAndSettle();
    expect(find.text('Descuento pendiente de aprobación'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await repo.quoteAction('q-1051', 'approve_discount');
    container.invalidate(opportunityQuotesProvider);
    await tester.pumpAndSettle();
    // Con una consulta bloqueante abierta tampoco: hay que cerrarla.
    await tester.tap(find.byTooltip('Cambiar estado').first);
    await tester.pumpAndSettle();
    expect(find.text('Hay una consulta bloqueante abierta.'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await repo.closeRfi('rfi-1');
    container.invalidate(kildeRfisProvider);
    await tester.pumpAndSettle();

    await choose('Marcar como enviada');
    var rows = await repo.quotations(opportunityId: 'opp-2');
    expect(rows.first.status, 'sent');

    // Enviada: ahora se puede objetar, rechazar o aprobar.
    await choose('Marcar como objetada');
    await tester.enterText(find.byType(TextField).last, 'Precio alto');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    rows = await repo.quotations(opportunityId: 'opp-2');
    expect(rows.first.status, 'objected');

    // Objetada: se puede reenviar o corregir.
    await tester.tap(find.byTooltip('Cambiar estado').first);
    await tester.pumpAndSettle();
    expect(find.text('Marcar como enviada'), findsOneWidget);
    expect(find.textContaining('nueva versión en borrador'), findsOneWidget);
  });

  testWidgets('con la cotización aprobada se adjunta la OC', (tester) async {
    final container = await pump(
      tester,
      const OpportunityScreen(opportunityId: 'opp-2'),
    );
    final repo = container.read(crmRepositoryProvider);
    expect(find.text('Adjuntar OC'), findsNothing);

    await repo.quoteAction('q-1051', 'approve_discount');
    await repo.closeRfi('rfi-1');
    container
      ..invalidate(opportunityQuotesProvider)
      ..invalidate(kildeRfisProvider);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cambiar estado').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marcar como enviada'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cambiar estado').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marcar como aprobada'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Adjuntar OC'));
    await tester.pumpAndSettle();
    Finder field(String label) => find.widgetWithText(TextField, label);
    await tester.enterText(field('Número'), 'OC-77');
    await tester.enterText(
      field('Fecha de recepción (AAAA-MM-DD)'),
      '2026-12-18',
    );
    await tester.enterText(field('Monto neto'), '1000');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    final rows = await repo.quotations(opportunityId: 'opp-2');
    expect(rows.first.poNumber, 'OC-77');
    expect(find.text('Adjuntar OC'), findsNothing);
  });

  testWidgets('no se puede cotizar una oportunidad sin levantamiento', (
    tester,
  ) async {
    await pump(tester, const OpportunityScreen(opportunityId: 'opp-2'));
    await tester.tap(find.text('Crear cotización').first);
    await tester.pumpAndSettle();
    expect(find.text('Falta el levantamiento'), findsOneWidget);
    expect(
      find.textContaining('No se puede cotizar sin levantamiento'),
      findsOneWidget,
    );
    expect(find.byType(Dialog).evaluate().length, 1);
    await tester.tap(find.text('Entendido'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Subir cotización (PDF)'));
    await tester.pumpAndSettle();
    expect(find.text('Falta el levantamiento'), findsOneWidget);
  });

  testWidgets(
    'el formulario exige levantamiento por defecto y se puede quitar',
    (
      tester,
    ) async {
      final container = await pump(tester, const PipelineScreen());
      final repo = container.read(crmRepositoryProvider);
      final stages = await repo.stages();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: OpportunityForm(stages: stages, clients: const []),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final tile = find.widgetWithText(
        SwitchListTile,
        'Exige levantamiento para cotizar',
      );
      await tester.ensureVisible(tile);
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(tile).value, isFalse);
      await tester.enterText(
        find.widgetWithText(TextField, 'Título'),
        'Sin levantamiento',
      );
      final before = (await repo.opportunities()).length;
      await tester.ensureVisible(find.text('Crear'));
      await tester.tap(find.text('Crear'));
      await tester.pumpAndSettle();
      final rows = await repo.opportunities();
      expect(rows.length, before + 1);
      expect(
        rows.firstWhere((r) => r.title == 'Sin levantamiento').requiresSurvey,
        isFalse,
      );
    },
  );

  testWidgets('en Prospección no sale el cuadro de cotizaciones', (
    tester,
  ) async {
    // opp-4 está en Prospección y tiene una cotización antigua: igual se oculta.
    await pump(tester, const OpportunityScreen(opportunityId: 'opp-4'));
    expect(find.text('Crear cotización'), findsNothing);
    expect(find.text('Subir cotización (PDF)'), findsNothing);
  });

  testWidgets('en Levantamiento no sale el cuadro de cotizaciones', (
    tester,
  ) async {
    await pump(tester, const OpportunityScreen(opportunityId: 'opp-1'));
    expect(find.text('Crear cotización'), findsNothing);
    expect(find.text('Subir cotización (PDF)'), findsNothing);
  });

  testWidgets('desde la etapa Cotización sale el cuadro de cotizaciones', (
    tester,
  ) async {
    await pump(tester, const OpportunityScreen(opportunityId: 'opp-2'));
    expect(find.text('Crear cotización'), findsWidgets);
  });

  Future<ProviderContainer> pumpForm(
    WidgetTester tester, {
    String? leadId,
    String? region,
    String? commune,
  }) async {
    final container = await pump(tester, const PipelineScreen());
    final stages = await container.read(crmRepositoryProvider).stages();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: OpportunityForm(
              stages: stages,
              clients: const [],
              initialLeadId: leadId,
              initialRegion: region,
              initialCommune: commune,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('la oportunidad de prospecto no pide cliente', (tester) async {
    await pumpForm(tester, leadId: 'lead-1');
    expect(find.text('Título'), findsOneWidget);
    expect(find.text('Cliente'), findsNothing);
  });

  testWidgets('crear una oportunidad no pide el monto estimado', (
    tester,
  ) async {
    await pumpForm(tester);
    expect(find.text('Valor estimado (CLP)'), findsNothing);
  });

  testWidgets('la oportunidad nace con la región y comuna del prospecto', (
    tester,
  ) async {
    final container = await pumpForm(
      tester,
      leadId: 'lead-1',
      region: 'RM',
      commune: 'Providencia',
    );
    await tester.enterText(find.widgetWithText(TextField, 'Título'), 'Desde P');
    final repo = container.read(crmRepositoryProvider);
    await tester.ensureVisible(find.text('Crear'));
    await tester.tap(find.text('Crear'));
    await tester.pumpAndSettle();
    final created = (await repo.opportunities()).firstWhere(
      (r) => r.title == 'Desde P',
    );
    expect(created.region, 'METROPOLITANA');
    expect(created.commune, 'Providencia');
  });

  testWidgets('la oportunidad de cliente sí pide cliente', (tester) async {
    await pumpForm(tester);
    expect(find.text('Cliente'), findsOneWidget);
  });

  testWidgets('mover una tarjeta a Cotización sin levantamiento avisa', (
    tester,
  ) async {
    await pump(tester, const PipelineScreen());
    final menu = find.byTooltip('Acciones');
    expect(menu, findsWidgets);
    await tester.tap(menu.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mover a Cotización').last);
    await tester.pumpAndSettle();
    expect(find.text('Falta el levantamiento'), findsOneWidget);
  });

  testWidgets('al pasar a Cotización se ofrece crear o adjuntar el PDF', (
    tester,
  ) async {
    final container = await pump(tester, const PipelineScreen());
    await container
        .read(crmRepositoryProvider)
        .linkLevantamiento(surveyId: 'sv-chillan', opportunityId: 'opp-1');
    container.invalidate(opportunitiesProvider);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Acciones').at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mover a Cotización').last);
    await tester.pumpAndSettle();
    expect(find.text('Pasar a Cotización'), findsWidgets);
    expect(find.text('Crear cotización'), findsOneWidget);
    expect(find.text('Adjuntar PDF'), findsOneWidget);
    expect(find.text('Después'), findsOneWidget);
  });

  testWidgets('la cotización aprobada guía la OC paso a paso', (tester) async {
    final container = await pump(
      tester,
      const OpportunityScreen(opportunityId: 'opp-2'),
    );
    final repo = container.read(crmRepositoryProvider);
    await repo.quoteAction('q-1051', 'approve_discount');
    await repo.closeRfi('rfi-1');
    await repo.quoteAction('q-1051', 'send');
    await repo.quoteAction('q-1051', 'accept');
    container
      ..invalidate(opportunityQuotesProvider)
      ..invalidate(kildeRfisProvider);
    await tester.pumpAndSettle();

    // Sin OC: franja con el botón principal.
    expect(find.text('Falta la orden de compra'), findsOneWidget);
    expect(find.text('Adjuntar OC'), findsOneWidget);

    await repo.registerClientPo(
      quotationId: 'q-1051',
      number: 'OC-77',
      receivedOn: '2026-12-18',
      netAmount: '1000',
    );
    container.invalidate(opportunityQuotesProvider);
    await tester.pumpAndSettle();
    // OC sin archivo: pide el archivo.
    expect(find.text('OC OC-77 registrada, sin archivo'), findsOneWidget);
    expect(find.text('Subir archivo de la OC'), findsOneWidget);

    await repo.uploadClientPoFile(
      quotationId: 'q-1051',
      bytes: const [1, 2],
      filename: 'oc.pdf',
    );
    container.invalidate(opportunityQuotesProvider);
    await tester.pumpAndSettle();
    // Completa: se puede ver el archivo y seguir a la reunión.
    expect(find.text('OC OC-77 con archivo'), findsOneWidget);
    expect(find.text('Ver archivo'), findsOneWidget);
    expect(find.text('Pasar a reunión técnico-comercial'), findsOneWidget);
  });

  testWidgets('sin el archivo de la OC no se pasa a la reunión', (
    tester,
  ) async {
    late ProviderContainer container;
    var moved = false;
    container = await pump(
      tester,
      Consumer(
        builder: (context, ref, _) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async {
                final repo = ref.read(crmRepositoryProvider);
                final deal = await repo.retrieve('opp-2');
                final stages = await repo.stages();
                final target = techMeetingStage(stages)!;
                moved = await showPassToTechMeeting(
                  context,
                  ref,
                  deal: deal,
                  target: target,
                  pickFile: () async => const ClientPoFile(
                    name: 'oc-77.pdf',
                    bytes: [1, 2, 3],
                  ),
                );
              },
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    final repo = container.read(crmRepositoryProvider);
    await repo.quoteAction('q-1051', 'approve_discount');
    await repo.closeRfi('rfi-1');
    await repo.quoteAction('q-1051', 'send');
    await repo.quoteAction('q-1051', 'accept');
    await repo.registerClientPo(
      quotationId: 'q-1051',
      number: 'OC-77',
      receivedOn: '2026-12-18',
      netAmount: '1000',
    );

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(
      find.text('Falta subir el archivo de la OC (PDF o imagen).'),
      findsOneWidget,
    );
    // Sin archivo, el botón para pasar de etapa está apagado.
    final pass = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Pasar de etapa'),
    );
    expect(pass.onPressed, isNull);

    await tester.tap(find.text('Subir archivo de la OC'));
    await tester.pumpAndSettle();
    expect(find.text('Archivo de la OC adjunto.'), findsOneWidget);
    await tester.tap(find.text('Pasar de etapa'));
    await tester.pumpAndSettle();
    expect(moved, isTrue);
  });

  testWidgets('mover a la reunión técnico-comercial sin OC la pide', (
    tester,
  ) async {
    await pump(tester, const PipelineScreen());
    await tester.tap(find.byTooltip('Acciones').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mover a Reunión técnico-comercial').last);
    await tester.pumpAndSettle();
    expect(find.text('Falta la orden de compra'), findsOneWidget);
  });

  testWidgets('la ficha no ofrece mover a una etapa oculta', (tester) async {
    await pump(tester, const OpportunityScreen(opportunityId: 'opp-1'));
    expect(find.text('Levantamiento'), findsWidgets);
    expect(find.text('Captación'), findsNothing);
  });

  testWidgets('las tareas se ven en un mini kanban por estado', (tester) async {
    await pump(tester, const OpportunityScreen(opportunityId: 'opp-1'));
    for (final column in ['Por hacer', 'En curso', 'Hecha']) {
      expect(find.text(column), findsOneWidget);
    }
    expect(find.text('1 de 3 hechas · 5/7 pts'), findsNothing);
    expect(find.textContaining('de 3 hechas'), findsOneWidget);
    expect(find.text('Llamar al APR Valle del Itata'), findsOneWidget);
  });

  testWidgets('mover una tarea a En curso y completarla con evidencia', (
    tester,
  ) async {
    await pump(tester, const OpportunityScreen(opportunityId: 'opp-1'));
    await tester.tap(find.byTooltip('Acciones').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mover a Hecha').first);
    await tester.pumpAndSettle();
    expect(find.text('Completar tarea'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).last,
      'Confirmó la visita',
    );
    await tester.tap(find.text('Marcar como hecha'));
    await tester.pumpAndSettle();
    expect(find.textContaining('2 de 3 hechas'), findsOneWidget);
  });

  testWidgets('los tipos de tarea son los de siempre y se pueden crear más', (
    tester,
  ) async {
    await pump(tester, const OpportunityScreen(opportunityId: 'opp-1'));
    await tester.tap(find.text('Nueva tarea'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tarea').last);
    await tester.pumpAndSettle();
    for (final type in [
      'Llamada',
      'Correo',
      'Reunión',
      'Visita',
      'Nota',
      'Otro',
    ]) {
      expect(find.textContaining(type), findsWidgets, reason: type);
    }
    expect(find.text('Programación de instalación'), findsNothing);
    expect(find.text('Reunión de levantamiento'), findsNothing);
    expect(find.textContaining('Hito'), findsNothing);
    await tester.tapAt(const Offset(5, 5)); // cierra el menú
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crear nuevo tipo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Cobranza');
    await tester.tap(find.text('Crear'));
    await tester.pumpAndSettle();
    expect(find.text('Cobranza'), findsWidgets);
  });

  testWidgets('agregar rápido: título y Enter crea la tarea en la columna', (
    tester,
  ) async {
    await pump(tester, const OpportunityScreen(opportunityId: 'opp-1'));
    await tester.tap(find.text('Agregar').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Pedir permiso DGA');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Pedir permiso DGA'), findsOneWidget);
    expect(find.textContaining('de 4 hechas'), findsOneWidget);
  });

  testWidgets('de Prospección a Levantamiento se agenda la visita y la ficha', (
    tester,
  ) async {
    await pump(tester, const OpportunityScreen(opportunityId: 'opp-4'));
    await tester.tap(find.text('Levantamiento').first);
    await tester.pumpAndSettle();
    expect(find.text('Quién hace el levantamiento'), findsOneWidget);
    expect(find.text('Crear la ficha de levantamiento'), findsOneWidget);
    await tester.tap(find.text('Pasar a Levantamiento').last);
    await tester.pumpAndSettle();
    // La oportunidad ya está en Levantamiento y tiene la visita como tarea.
    expect(find.textContaining('95%'), findsNothing);
    expect(find.text('Levantamiento en terreno'), findsOneWidget);
  });

  testWidgets('en Levantamiento sin ficha se ofrece registrarlo o elegirlo', (
    tester,
  ) async {
    await pump(tester, const OpportunityScreen(opportunityId: 'opp-1'));
    expect(find.text('Registrar levantamiento'), findsOneWidget);
    await tester.tap(find.text('Elegir uno existente'));
    await tester.pumpAndSettle();
    expect(find.text('Elegir un levantamiento existente'), findsOneWidget);
  });

  testWidgets('los hitos de Strøm no aparecen como tareas', (tester) async {
    await pump(tester, const OpportunityScreen(opportunityId: 'opp-7'));
    expect(find.text('Instalación en Los Niches'), findsNothing);
    expect(find.text('Sin tareas'), findsWidgets);
  });

  testWidgets('al pasar a En curso se ofrece adjuntar recursos y notas', (
    tester,
  ) async {
    await pump(tester, const OpportunityScreen(opportunityId: 'opp-1'));
    // La tarea "Presentación de propuesta" está por hacer.
    final card = find.ancestor(
      of: find.text('Presentación de propuesta en junta de vecinos APR'),
      matching: find.byType(Column),
    );
    expect(card, findsWidgets);
    await tester.tap(find.byTooltip('Acciones').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mover a En curso').first);
    await tester.pumpAndSettle();
    expect(find.text('Tarea en curso'), findsOneWidget);
    expect(find.text('Adjuntar archivo'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Reunión confirmada');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Tarea en curso'), findsNothing);
  });

  testWidgets('crear una tarea la deja en Por hacer', (tester) async {
    await pump(tester, const OpportunityScreen(opportunityId: 'opp-1'));
    await tester.tap(find.text('Nueva tarea'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Enviar planos');
    await tester.tap(find.text('Crear tarea'));
    await tester.pumpAndSettle();
    expect(find.text('Enviar planos'), findsOneWidget);
    expect(find.textContaining('de 4 hechas'), findsOneWidget);
  });
}

class _AdminSession extends Session {
  @override
  FutureOr<AuthSession> build() => const AuthSession(
    token: 't',
    branchId: '1',
    enabledApps: ['customers', 'sales'],
    branches: [BranchAssignment(branchId: 1, roleCode: 'ADM')],
  );
}

class _Capture implements HttpClientAdapter {
  RequestOptions? last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    last = options;
    return ResponseBody.fromString(
      jsonEncode({'id': 'o-1', 'title': 'Pozo'}),
      201,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
