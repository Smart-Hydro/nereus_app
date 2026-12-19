import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/features/fichas/presentation/levantamientos_screen.dart';
import 'package:nereus_app/features/fichas/providers/fichas_provider.dart';

Future<void> chooseCompany(WidgetTester tester, String name) async {
  await tester.tap(find.text('Empresa *'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
}

void main() {
  Future<ProviderContainer> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [dataModeProvider.overrideWithValue(NereusDataMode.fixture)],
    );
    addTearDown(container.dispose);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const LevantamientosScreen()),
        GoRoute(
          path: '/levantamientos/fill/:id',
          builder: (_, _) => const Scaffold(body: Text('formulario')),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    final repo = container.read(levantamientoRepositoryProvider);
    if ((await repo.templates()).isEmpty) {
      await repo.createTemplate(name: 'Pozo', questions: const []);
      container.invalidate(levantamientoTemplatesProvider);
      await tester.pumpAndSettle();
    }
    return container;
  }

  testWidgets('usar plantilla guarda la línea de negocio elegida', (
    tester,
  ) async {
    final container = await pump(tester);
    await tester.tap(find.text('Nuevo levantamiento').first);
    await tester.pumpAndSettle();
    await chooseCompany(tester, 'Comunidad de Aguas El Huape');
    await tester.tap(find.text('Sin línea').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Telemetría').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crear levantamiento'));
    await tester.pumpAndSettle();

    expect(find.text('formulario'), findsOneWidget);
    final rows = await container.read(levantamientoRepositoryProvider).list();
    final created = rows.firstWhere((row) => row.businessLineName != null);
    expect(created.businessLineName, 'Telemetría');
    expect(created.clientId, '2');
    // Única planta de la empresa: se elige sola.
    expect(created.plantName, 'Principal');
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('cancelar no crea el levantamiento', (tester) async {
    final container = await pump(tester);
    final repo = container.read(levantamientoRepositoryProvider);
    final before = (await repo.list()).length;
    await tester.tap(find.text('Nuevo levantamiento').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect((await repo.list()).length, before);
  });

  testWidgets('no crea sin empresa ni sin planta', (tester) async {
    final container = await pump(tester);
    final repo = container.read(levantamientoRepositoryProvider);
    final before = (await repo.list()).length;
    await tester.tap(find.text('Nuevo levantamiento').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crear levantamiento'));
    await tester.pumpAndSettle();
    expect(find.text('Elige la empresa.'), findsOneWidget);

    await chooseCompany(tester, 'Agrícola Santa Rosa SpA');
    await tester.tap(find.text('Crear levantamiento'));
    await tester.pumpAndSettle();
    expect(find.text('Elige la planta.'), findsOneWidget);
    expect((await repo.list()).length, before);
  });

  testWidgets('con varias plantas, la elegida se guarda sin avisos', (
    tester,
  ) async {
    final container = await pump(tester);
    await tester.tap(find.text('Nuevo levantamiento').first);
    await tester.pumpAndSettle();
    await chooseCompany(tester, 'Agrícola Santa Rosa SpA');
    await tester.tap(find.text('Planta *'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Planta Itata').last);
    await tester.pumpAndSettle();
    expect(find.text('Elige la planta.'), findsNothing);
    await tester.tap(find.text('Crear levantamiento'));
    await tester.pumpAndSettle();
    expect(find.text('Elige la planta.'), findsNothing);
    expect(find.text('formulario'), findsOneWidget);
    final rows = await container.read(levantamientoRepositoryProvider).list();
    expect(rows.any((r) => r.plantName != null), isTrue);
    await tester.pump(const Duration(seconds: 5));
  });
}
