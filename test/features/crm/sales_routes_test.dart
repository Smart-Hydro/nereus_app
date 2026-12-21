import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/cache/read_cache.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/crm/data/fixture_crm_repository.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/sales_routes.dart';
import 'package:nereus_app/features/crm/presentation/my_pending_screen.dart';
import 'package:nereus_app/features/crm/presentation/route_actions.dart';
import 'package:nereus_app/features/crm/presentation/sales_routes_ui.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

class _Repo extends FixtureCrmRepository {
  final saved = <Map<String, dynamic>>[];
  final enrolled = <String>[];

  @override
  Future<SalesRoute> saveSalesRoute(
    Map<String, dynamic> body, {
    String? id,
  }) async {
    saved.add(body);
    return super.saveSalesRoute(body, id: id);
  }

  final completed = <String, Map<String, dynamic>>{};

  @override
  Future<SalesRouteRun> completeRouteRun(
    String runId,
    Map<String, dynamic> body,
  ) {
    completed[runId] = body;
    return super.completeRouteRun(runId, body);
  }

  @override
  Future<void> enrollInRoute(String opportunityId, String routeId) async {
    enrolled.add('$opportunityId:$routeId');
    return super.enrollInRoute(opportunityId, routeId);
  }
}

Future<void> _pump(WidgetTester tester, _Repo repo, Widget child) async {
  tester.view.physicalSize = const Size(1400, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        readCacheProvider.overrideWithValue(ReadCache.memory()),
        crmRepositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'desde Prospectos muestra solo rutas aplicables y conserva los pasos al quitar el primero',
    (tester) async {
      await _pump(
        tester,
        _Repo(),
        Consumer(
          builder: (context, ref, _) => TextButton(
            onPressed: () => showRoutesManager(context, ref, target: 'LEAD'),
            child: const Text('Abrir estudio'),
          ),
        ),
      );
      await tester.tap(find.text('Abrir estudio'));
      await tester.pumpAndSettle();
      expect(find.text('Primer contacto'), findsNothing);
      expect(find.text('Prospección con reunión'), findsOneWidget);
      await tester.tap(find.text('Usar este ejemplo'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Quitar paso').first);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.widgetWithText(TextField, 'Título').first)
            .controller!
            .text,
        'Presentar la propuesta de valor',
      );
    },
  );

  testWidgets('el ejemplo del estudio se guarda como plantilla sin activarse', (
    tester,
  ) async {
    final repo = _Repo();
    await _pump(tester, repo, const SalesRoutesSection());
    await tester.tap(find.text('Gestionar'));
    await tester.pumpAndSettle();
    expect(find.text('Estudio de rutas'), findsOneWidget);
    await tester.tap(find.text('Usar este ejemplo'));
    await tester.pumpAndSettle();
    expect(repo.saved, isEmpty);
    await tester.enterText(
      find.widgetWithText(TextField, 'Nombre'),
      'Seguimiento personal',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    final body = repo.saved.single;
    expect(body['target'], 'LEAD');
    expect(body['team'], false);
    expect(body['name'], 'Seguimiento personal');
    final steps = (body['steps'] as List).cast<Map<String, dynamic>>();
    expect(steps.map((s) => s['day_offset']), [0, 1, 3]);
    expect(steps[1]['email_mode'], 'REVIEW');
    expect(steps[2]['condition'], 'NO_CONTACT');
    expect(repo.enrolled, isEmpty);
  });

  testWidgets('en móvil el plan avisa si hay envíos automáticos', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: RoutePlanDialog(
          route: SalesRoute(
            id: 'test',
            name: 'Seguimiento',
            steps: List.filled(
              15,
              const SalesRouteStep(
                stepType: 'EMAIL',
                emailMode: 'AUTO',
                title: 'Mensaje',
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.textContaining('pueden salir al confirmar'), findsOneWidget);
    expect(find.text('Confirmar ruta').hitTestable(), findsOneWidget);
  });

  test('la ruta lee la API y arma el cuerpo para guardar', () {
    final route = SalesRoute.fromJson(const {
      'id': 'r1',
      'name': 'Primer contacto',
      'trigger_stage_id': null,
      'stop_on_stage_change': false,
      'active_enrollments': 3,
      'steps': [
        {
          'id': 's1',
          'day_offset': 2,
          'hour': 10,
          'step_type': 'EMAIL',
          'title': 'Correo',
          'subject': 'Hola',
          'email_mode': 'AUTO',
          'condition': 'NO_CONTACT',
        },
      ],
    });
    expect(route.stopOnStageChange, isFalse);
    expect(route.triggerStageId, isNull);
    expect(route.steps.single.summary, 'Día 2 · 10:00 · Correo (enviar solo)');
    final body = SalesRoute.body(
      name: 'x',
      steps: [
        const SalesRouteStep(stepType: 'CALL', title: 'Llamar', subject: 'no'),
      ],
    );
    final step = (body['steps'] as List).single as Map;
    expect(step['subject'], '');
    expect(step['email_mode'], 'REVIEW');
  });

  test('la tarea trae el borrador del correo de la ruta', () {
    final task = FollowUpItem.fromJson(const {
      'id': 'a1',
      'description': 'Revisar y enviar · Correo',
      'activity_type': 'EMAIL',
      'route_email': {
        'run_id': 'run-1',
        'route_name': 'Primer contacto',
        'status': 'TASK',
        'recipient': 'ana@riego.cl',
        'subject': 'Hola Ana',
        'body': 'Texto',
      },
    });
    expect(task.routeEmail?.awaitingReview, isTrue);
    expect(task.routeEmail?.subject, 'Hola Ana');
    expect(
      FollowUpItem.fromJson(const {'id': 'a2', 'description': 'x'}).routeEmail,
      isNull,
    );
  });

  testWidgets('la oportunidad se agrega a una ruta y muestra sus pasos', (
    tester,
  ) async {
    final repo = _Repo();
    await _pump(
      tester,
      repo,
      OpportunityRoutesCard(
        opportunityId: 'opp-1',
        canWrite: true,
        onChanged: () async {},
      ),
    );
    expect(find.textContaining('Sin rutas'), findsOneWidget);

    await tester.tap(find.text('Aplicar ruta'));
    await tester.pumpAndSettle();
    // Solo se ofrecen las rutas de oportunidades.
    expect(find.text('Prospección con reunión'), findsNothing);
    await tester.tap(find.text('Primer contacto'));
    await tester.pumpAndSettle();
    expect(find.text('Plan: Primer contacto'), findsOneWidget);
    expect(repo.enrolled, isEmpty);
    await tester.tap(find.text('Confirmar ruta'));
    await tester.pumpAndSettle();

    expect(repo.enrolled, ['opp-1:route-demo-1']);
    expect(find.text('En curso'), findsOneWidget);
    expect(
      find.textContaining('Llamar a {nombre} · Por hacer'),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Llamar'), findsOneWidget);
    expect(
      find.textContaining('Correo de seguimiento · Programado'),
      findsOneWidget,
    );
  });

  testWidgets('el líder crea una ruta con un correo que sale solo', (
    tester,
  ) async {
    final repo = _Repo();
    await _pump(tester, repo, const SalesRoutesSection());
    await tester.tap(find.text('Gestionar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nueva ruta'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Nombre'),
      'Reactivar',
    );
    await tester.tap(find.text('Agregar paso'));
    await tester.pumpAndSettle();
    // Paso 2: correo automático.
    await tester.tap(find.text('Tarea').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Correo').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enviar solo'));
    await tester.pumpAndSettle();
    final titles = find.widgetWithText(TextField, 'Título');
    await tester.enterText(titles.last, 'Bienvenida');
    await tester.enterText(
      find.widgetWithText(TextField, 'Asunto'),
      'Hola {nombre}',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    final body = repo.saved.single;
    expect(body['name'], 'Reactivar');
    expect(body['target'], 'OPPORTUNITY');
    expect(body['team'], isFalse);
    final steps = body['steps'] as List;
    expect(steps, hasLength(2));
    expect((steps[1] as Map)['step_type'], 'EMAIL');
    expect((steps[1] as Map)['email_mode'], 'AUTO');
    expect((steps[1] as Map)['day_offset'], 2);
    expect((steps[1] as Map)['subject'], 'Hola {nombre}');
  });

  test('WhatsApp arma el link con el número chileno y el mensaje', () {
    expect(
      whatsappUri('+56 9 1111 2222', 'Hola Ana').toString(),
      'https://wa.me/56911112222?text=Hola+Ana',
    );
    expect(whatsappNumber('9 1111 2222'), '56911112222');
    expect(whatsappNumber('0056911112222'), '56911112222');
  });

  test('el plan pone cada acción en su día y hora', () {
    const route = SalesRoute(
      id: 'r',
      name: 'x',
      steps: [
        SalesRouteStep(stepType: 'MEETING', title: 'Reunión'),
        SalesRouteStep(dayOffset: 2, hour: 15, stepType: 'CALL', title: 'C'),
      ],
    );
    final plan = routePlan(route, DateTime(2026, 12, 21, 11, 30));
    // El día 0 a las 9 ya pasó: queda para ahora.
    expect(plan[0].$1, DateTime(2026, 12, 21, 11, 30));
    expect(plan[1].$1, DateTime(2026, 12, 23, 15));
  });

  test('la ruta trae destino, dueño y reunión con Meet', () {
    final route = SalesRoute.fromJson(const {
      'id': 'r',
      'name': 'Mía',
      'target': 'LEAD',
      'owner_id': 7,
      'owner_name': 'Ana',
      'can_edit': true,
      'steps': [
        {
          'step_type': 'MEETING',
          'title': 'Reunión',
          'duration_minutes': 45,
          'with_meet': false,
        },
      ],
    });
    expect(route.forLeads, isTrue);
    expect(route.isTeam, isFalse);
    expect(
      route.steps.single.summary,
      'Día 0 · 09:00 · Reunión con Meet (45 min, sin Meet)',
    );
    final body = SalesRoute.body(
      name: 'x',
      target: 'LEAD',
      triggerStageId: 'st',
      steps: route.steps,
    );
    expect(body['trigger_stage_id'], isNull);
    expect(((body['steps'] as List).single as Map)['duration_minutes'], 45);
  });

  testWidgets('el vendedor aplica su ruta al prospecto y agenda la reunión '
      'con Meet', (tester) async {
    final repo = _Repo();
    await _pump(
      tester,
      repo,
      RoutesCard(leadId: 'lead-1', canWrite: true, onChanged: () async {}),
    );
    await tester.tap(find.text('Aplicar ruta'));
    await tester.pumpAndSettle();
    expect(find.text('Primer contacto'), findsNothing);
    await tester.tap(find.text('Prospección con reunión'));
    await tester.pumpAndSettle();
    expect(find.text('Reunión de diagnóstico con {nombre}'), findsOneWidget);
    await tester.tap(find.text('Confirmar ruta'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Confirmar reunión · Programado'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Agendar'));
    await tester.pumpAndSettle();
    expect(find.text('Agendar reunión'), findsOneWidget);
    expect(find.text('contacto@demo.cl'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Agendar'),
      ),
    );
    await tester.pumpAndSettle();

    final body = repo.completed.values.single;
    expect(body['minutes'], 45);
    expect(body['attendees'], ['contacto@demo.cl']);
    expect(body['with_meet'], isTrue);
    expect(find.text('Reunión agendada'), findsOneWidget);
    expect(find.text('https://meet.google.com/demo-abcd-efg'), findsOneWidget);
    await tester.tap(find.text('Copiar link'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('Abrir Meet'), findsOneWidget);
  });

  testWidgets('la nota en Keep se puede guardar solo en Nereus', (
    tester,
  ) async {
    final repo = _Repo();
    await repo.enrollLeadInRoute('lead-2', 'route-demo-2');
    // Marca como pendientes también las del día 1.
    final enrollment = (await repo.leadRoutes('lead-2')).single;
    final keep = enrollment.runs.firstWhere((r) => r.stepType == 'KEEP');
    await _pump(
      tester,
      repo,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => runRouteAction(
            context,
            run: keep,
            routeName: enrollment.routeName,
            contact: enrollment.contact,
          ),
          child: const Text('abrir'),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Crear en Keep'), findsOneWidget);
    await tester.tap(find.text('Guardar en Nereus'));
    await tester.pumpAndSettle();
    expect(repo.completed[keep.id]?['local'], isTrue);
  });

  testWidgets('Mis pendientes muestra las acciones de rutas que tocan', (
    tester,
  ) async {
    final repo = _Repo();
    await repo.enrollLeadInRoute('lead-3', 'route-demo-2');
    await _pump(
      tester,
      repo,
      const SizedBox(height: 900, child: MyPendingScreen()),
    );
    expect(find.textContaining('Acciones de tus rutas'), findsOneWidget);
    expect(find.text('Reunión de diagnóstico con {nombre}'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Agendar'), findsOneWidget);
  });
}
