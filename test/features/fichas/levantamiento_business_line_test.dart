import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/features/fichas/presentation/levantamientos_screen.dart';
import 'package:nereus_app/features/fichas/providers/fichas_provider.dart';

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
    await tester.tap(find.text('Usar en terreno').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sin línea').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Telemetría').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    expect(find.text('formulario'), findsOneWidget);
    final rows = await container.read(levantamientoRepositoryProvider).list();
    expect(rows.map((row) => row.businessLineName), contains('Telemetría'));
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('cancelar no crea el levantamiento', (tester) async {
    final container = await pump(tester);
    final repo = container.read(levantamientoRepositoryProvider);
    final before = (await repo.list()).length;
    await tester.tap(find.text('Usar en terreno').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect((await repo.list()).length, before);
  });
}
