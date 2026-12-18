import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/catalog/providers/journey_providers.dart';
import 'package:nereus_app/features/customers/domain/client_models.dart';
import 'package:nereus_app/features/fichas/data/fixture_levantamiento_repository.dart';
import 'package:nereus_app/features/fichas/data/fixture_store.dart';
import 'package:nereus_app/features/fichas/domain/device_location.dart';
import 'package:nereus_app/features/fichas/domain/kilde_form.dart';
import 'package:nereus_app/features/fichas/presentation/levantamiento_fill_screen.dart';

void main() {
  testWidgets('el formulario muestra el avance, las secciones y guardar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = FixtureStore.seeded();
    final repo = FixtureLevantamientoRepository(store);
    final survey = await repo.publish(
      title: 'Levantamiento Kilde',
      questions: kildeFormQuestions,
      clientId: '2',
      plantId: 'p',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dataModeProvider.overrideWithValue(NereusDataMode.fixture),
          fixtureStoreProvider.overrideWithValue(store),
          levantamientoRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (_, _) => LevantamientoFillScreen(surveyId: survey.id),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Avance siempre a la vista y guardar sin buscarlo al final.
    expect(find.text('0 de 5 obligatorias'), findsOneWidget);
    expect(find.text('Guardar en la ficha'), findsOneWidget);
    // Una ficha por sección, con salto directo.
    expect(find.text('1. Información del levantamiento'), findsWidgets);
    expect(find.text('SECCIONES'), findsOneWidget);
    final entry = find.text('5. Instalación');
    expect(entry, findsWidgets);
    await tester.tap(entry.first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Usar mi ubicación llena las coordenadas del punto', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = FixtureStore.seeded();
    final repo = FixtureLevantamientoRepository(store);
    final survey = await repo.publish(
      title: 'Levantamiento Kilde',
      questions: kildeFormQuestions,
      clientId: '2',
      plantId: 'p',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dataModeProvider.overrideWithValue(NereusDataMode.fixture),
          fixtureStoreProvider.overrideWithValue(store),
          levantamientoRepositoryProvider.overrideWithValue(repo),
          deviceLocationProvider.overrideWithValue(
            () async => (lat: -36.6066, lng: -72.1034),
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (_, _) => LevantamientoFillScreen(surveyId: survey.id),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final button = find.text('Usar mi ubicación');
    expect(button, findsNWidgets(2));
    await tester.ensureVisible(button.first);
    await tester.tap(button.first);
    await tester.pumpAndSettle();
    expect(find.text('-36.606600, -72.103400'), findsOneWidget);
    expect(find.text('Ver en el mapa'), findsOneWidget);
  });

  testWidgets('la empresa y la región del cliente vienen rellenas', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = FixtureStore.seeded();
    final repo = FixtureLevantamientoRepository(store);
    final survey = await repo.publish(
      title: 'Levantamiento Kilde',
      questions: kildeFormQuestions,
      clientId: '2',
      plantId: 'p',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dataModeProvider.overrideWithValue(NereusDataMode.fixture),
          fixtureStoreProvider.overrideWithValue(store),
          levantamientoRepositoryProvider.overrideWithValue(repo),
          customerClientsProvider.overrideWith(
            (ref) async => const [
              ClientItem(
                id: '2',
                name: 'Viña Lonquén SpA',
                region: 'Maule',
                email: 'contacto@lonquen.cl',
              ),
            ],
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (_, _) => LevantamientoFillScreen(surveyId: survey.id),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Viña Lonquén SpA'), findsWidgets);
    expect(find.text('Maule'), findsOneWidget);
    expect(find.text('contacto@lonquen.cl'), findsOneWidget);
  });

  testWidgets(
    'los datos del CRM aparecen aunque lleguen después del formulario',
    (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = FixtureStore.seeded();
      final repo = FixtureLevantamientoRepository(store);
      final survey = await repo.publish(
        title: 'Levantamiento Kilde',
        questions: kildeFormQuestions,
        clientId: '2',
        plantId: 'p',
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dataModeProvider.overrideWithValue(NereusDataMode.fixture),
            fixtureStoreProvider.overrideWithValue(store),
            levantamientoRepositoryProvider.overrideWithValue(repo),
            customerClientsProvider.overrideWith((ref) async {
              await Future<void>.delayed(const Duration(seconds: 2));
              return const [
                ClientItem(id: '2', name: 'Viña Lonquén SpA', region: 'Maule'),
              ];
            }),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light(),
            routerConfig: GoRouter(
              routes: [
                GoRoute(
                  path: '/',
                  builder: (_, _) =>
                      LevantamientoFillScreen(surveyId: survey.id),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      // Aún no se muestra un formulario vacío.
      expect(find.text('Nombre de la empresa'), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(find.text('Maule'), findsOneWidget);
    },
  );

  testWidgets('una nueva pasada se guarda aparte y conserva la anterior', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = FixtureStore.seeded();
    final repo = FixtureLevantamientoRepository(store);
    final survey = await repo.publish(
      title: 'Levantamiento Kilde',
      questions: kildeFormQuestions,
      clientId: '2',
      plantId: 'p',
    );
    await repo.submit(
      surveyId: survey.id,
      clientId: '2',
      answers: {
        'pozo': 'Pozo 1',
        'caudal': '12',
        'profundidad': '80',
        'energia': 'Sí',
        'conectividad': ['4G'],
      },
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dataModeProvider.overrideWithValue(NereusDataMode.fixture),
          fixtureStoreProvider.overrideWithValue(store),
          levantamientoRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (_, _) => LevantamientoFillScreen(surveyId: survey.id),
              ),
              GoRoute(
                path: '/levantamientos',
                builder: (_, _) => const SizedBox(),
              ),
              GoRoute(
                path: '/clients/:id',
                builder: (_, _) => const SizedBox(),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Pasada 1'), findsOneWidget);
    await tester.tap(find.text('Nueva pasada'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pasada 2'), findsOneWidget);
    await tester.tap(find.text('Guardar en la ficha'));
    await tester.pumpAndSettle();

    expect(await repo.responses(surveyId: survey.id), hasLength(2));
  });

  testWidgets('desde una oportunidad se agrega otro punto de captación', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = FixtureStore.seeded();
    final repo = FixtureLevantamientoRepository(store);
    final survey = await repo.publish(
      title: 'Levantamiento Kilde',
      questions: kildeFormQuestions,
      clientId: '2',
      plantId: 'p',
    );
    store.surveys[survey.id]!['opportunity_id'] = 'opp-1';
    String? opened;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dataModeProvider.overrideWithValue(NereusDataMode.fixture),
          fixtureStoreProvider.overrideWithValue(store),
          levantamientoRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (_, _) => LevantamientoFillScreen(
                  surveyId: survey.id,
                  onSaved: () {},
                  onOpenSurvey: (id) => opened = id,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Agregar otro punto de captación'));
    await tester.pumpAndSettle();
    expect(opened, isNotNull);
  });
}
