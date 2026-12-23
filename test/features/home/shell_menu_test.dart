import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/home/presentation/home_shell.dart';
import 'package:nereus_app/features/home/presentation/shell_bars.dart';
import 'package:nereus_app/features/home/presentation/shell_sidebar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/ui_prefs_fakes.dart';

void main() {
  test('Kilde sigue el flujo de venta, agrupado', () {
    const kilde = {
      'Hoy',
      'Venta',
      'Postventa',
      'Seguimiento',
      'Configuración',
    };
    expect(
      [
        for (final dest in shellDestinations)
          if (kilde.contains(dest.section)) dest.label,
      ],
      [
        'Mis pendientes',
        'Prospectos',
        'Pipeline',
        'Equipo de ventas',
        'Levantamientos',
        'Cotizaciones',
        'Cliente',
        'Renovaciones',
        'Consulta',
        'Resumen semanal',
        'Indicadores',
        'Equipo',
        'Fichas',
        'Catálogos',
      ],
    );
  });

  test('Kilde va primero y Strøm al final', () {
    expect(
      [for (final group in groupedShellDestinations()) group.section],
      [
        'Hoy',
        'Venta',
        'Postventa',
        'Seguimiento',
        'Configuración',
        'Monitoreo',
        'Activos',
        'Red',
        'Sistema',
        'Strøm — Operaciones',
      ],
    );
  });

  testWidgets('las secciones abren la actual y recuerdan lo elegido', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final prospectos = destinationIndexFor('/prospectos');
    Widget menu(Key key) => scoped(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ShellDesktopSidebar(
            key: key,
            selected: prospectos,
            onSelect: (_) {},
            session: null,
            onLogout: () {},
          ),
        ),
      ),
    );
    await tester.pumpWidget(menu(const ValueKey(1)));
    await tester.pumpAndSettle();
    expect(find.text('Prospectos'), findsOneWidget);
    expect(find.text('Mis pendientes'), findsOneWidget);
    expect(find.text('Cliente'), findsNothing);
    expect(find.text('En desarrollo'), findsOneWidget);
    expect(find.text('Check de terreno'), findsNothing);

    await tester.tap(find.text('POSTVENTA'));
    await tester.tap(find.text('HOY'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(menu(const ValueKey(2)));
    await tester.pumpAndSettle();
    expect(find.text('Cliente'), findsOneWidget);
    expect(find.text('Mis pendientes'), findsNothing);
  });

  testWidgets('en móvil "Más" abre el menú agrupado', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      scoped(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            drawer: ShellMobileDrawer(selected: 0, onSelect: (_) {}),
            bottomNavigationBar: ShellMobileBottomNav(
              selected: 0,
              onSelect: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.more_horiz));
    await tester.pumpAndSettle();
    expect(find.text('MONITOREO'), findsOneWidget);
    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('VENTA'), findsOneWidget);
  });

  test('cada destino resuelve a su propio índice', () {
    for (var i = 0; i < shellDestinations.length; i++) {
      final path = shellDestinations[i].path;
      expect(destinationIndexFor(path), i, reason: path);
    }
  });

  test('las barras compactas conservan sus destinos', () {
    List<String> paths(List<int> indexes) => [
      for (final i in indexes) shellDestinations[i].path,
    ];
    expect(paths(mobileDestinations), [
      '/kilde/pendientes',
      '/prospectos',
      '/pipeline',
      '/kilde/cotizaciones',
    ]);
    expect(paths(railDestinations), [
      '/home',
      '/devices',
      '/prospectos',
      '/clients',
      '/pipeline',
      '/fichas',
      '/tickets',
    ]);
  });
}
