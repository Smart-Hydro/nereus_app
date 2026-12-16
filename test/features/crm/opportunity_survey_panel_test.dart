import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/auth/domain/session_models.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/catalog/providers/journey_providers.dart';
import 'package:nereus_app/features/crm/presentation/opportunity_survey_panel.dart';
import 'package:nereus_app/features/customers/domain/client_models.dart';
import 'package:nereus_app/features/fichas/data/fixture_ficha_repository.dart';
import 'package:nereus_app/features/fichas/data/fixture_levantamiento_repository.dart';
import 'package:nereus_app/features/fichas/data/fixture_store.dart';
import 'package:nereus_app/features/fichas/domain/ensure_water_templates.dart';
import 'package:nereus_app/features/fichas/domain/water_templates.dart';

class _AdminSession extends Session {
  @override
  FutureOr<AuthSession> build() => const AuthSession(
    token: 't',
    branchId: '1',
    enabledApps: ['customers'],
    branches: [BranchAssignment(branchId: 1, roleCode: 'ADM')],
  );
}

void main() {
  late FixtureStore store;
  late FixtureFichaRepository fichas;
  late FixtureLevantamientoRepository levantamientos;

  setUp(() async {
    store = FixtureStore.seeded();
    fichas = FixtureFichaRepository(store);
    levantamientos = FixtureLevantamientoRepository(store);
    await ensureWaterTemplates(fichas: fichas, levantamientos: levantamientos);
  });

  Future<String> publishTenencias() async {
    final template = (await levantamientos.templates()).firstWhere(
      (item) => item.name == tenenciasTemplateName,
    );
    final published = await levantamientos.publish(
      title: template.name,
      questions: template.questions,
    );
    return published.id;
  }

  Widget wrap(String surveyId) {
    return ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(
          const AppConfig(debug: true, dataMode: NereusDataMode.fixture),
        ),
        fixtureStoreProvider.overrideWithValue(store),
        dataModeProvider.overrideWithValue(NereusDataMode.fixture),
        fichaRepositoryProvider.overrideWithValue(fichas),
        levantamientoRepositoryProvider.overrideWithValue(levantamientos),
        customerClientsProvider.overrideWith(
          (ref) async => store.clients.values.map(ClientItem.fromJson).toList(),
        ),
        sessionProvider.overrideWith(_AdminSession.new),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        // Sin GoRouter: si el panel navegara, la prueba fallaría.
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => showOpportunitySurvey(
                  context,
                  surveyId: surveyId,
                ),
                child: const Text('Abrir levantamiento'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('muestra el levantamiento en la misma página', (tester) async {
    final id = await publishTenencias();
    tester.view
      ..physicalSize = const Size(1280, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(wrap(id));
    await tester.tap(find.text('Abrir levantamiento'));
    await tester.pumpAndSettle();

    expect(find.text('Guardar en la ficha'), findsOneWidget);
    expect(find.text('Caudal otorgado'), findsOneWidget);
    expect(find.text('Abrir levantamiento'), findsOneWidget);
  });

  testWidgets('con cambios sin guardar pide confirmar antes de cerrar', (
    tester,
  ) async {
    final id = await publishTenencias();
    tester.view
      ..physicalSize = const Size(1280, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(wrap(id));
    await tester.tap(find.text('Abrir levantamiento'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Contacto en terreno (opcional)'),
      'Juan',
    );
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Cambios sin guardar'), findsOneWidget);

    await tester.tap(find.text('Seguir editando'));
    await tester.pumpAndSettle();
    expect(find.text('Guardar en la ficha'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();
    expect(find.text('Guardar en la ficha'), findsNothing);
  });
}
