import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/providers.dart' show sharedPreferencesProvider;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/core/widgets/guided_tour.dart';
import 'package:nereus_app/features/auth/domain/session_models.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/data/fixture_crm_repository.dart';
import 'package:nereus_app/features/crm/presentation/prospectos_map.dart';
import 'package:nereus_app/features/crm/presentation/prospectos_screen.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';

class _Session extends Session {
  @override
  FutureOr<AuthSession> build() => const AuthSession(
    token: 't',
    user: SessionUser(id: 42, email: 'test@example.com'),
    branchId: '1',
    enabledApps: ['customers'],
    branches: [BranchAssignment(branchId: 1, roleCode: 'KILDE_SALES_LEAD')],
  );
}

Future<void> _pump(WidgetTester tester, {bool reset = true}) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (reset) SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        sessionProvider.overrideWith(_Session.new),
        crmRepositoryProvider.overrideWithValue(FixtureCrmRepository()),
        kildeTeamProvider.overrideWith((ref) async => const []),
        leadMapTilesProvider.overrideWithValue(() => const SizedBox.shrink()),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const ProspectosScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Cada parada se prepara con pausas cortas (cambio de vista, scroll).
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pumpAndSettle();
}

Future<void> _next(WidgetTester tester) async {
  await tester.tap(find.text('Siguiente'));
  await _settle(tester);
}

void main() {
  testWidgets('en móvil permite ordenar y restablecer las seis columnas', (
    tester,
  ) async {
    await _pump(tester);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    for (final reset in [false, true]) {
      await tester.tap(find.byTooltip('Ordenar columnas'));
      await tester.pumpAndSettle();
      if (reset) {
        await tester.tap(find.text('Restablecer'));
      } else {
        await tester.drag(
          find.byIcon(Icons.drag_handle).first,
          const Offset(0, 130),
        );
      }
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.pumpAndSettle();
      final order = prefs.getStringList('crm.prospectos.columns.42')!;
      expect(order.first, reset ? 'notContacted' : 'withoutRequirement');
      expect(order.toSet(), hasLength(6));
    }
  });

  testWidgets('arrastra encabezados y conserva el orden al volver', (
    tester,
  ) async {
    await _pump(tester);
    Finder header(String name) =>
        find.byTooltip('Arrastra para mover la columna «$name»');
    final first = header('No contactado');
    final second = header('Sin acción');
    final destination = tester.getCenter(second);
    await tester.drag(first, destination - tester.getCenter(first));
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(first).dx,
      greaterThan(tester.getCenter(second).dx),
    );
    final card = find.text('Andrés Valenzuela');
    final gesture = await tester.startGesture(tester.getCenter(card));
    await gesture.moveBy(const Offset(-30, 0));
    await tester.pump();
    await gesture.moveTo(tester.getCenter(second) + const Offset(0, 90));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('Nueva acción'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(tester.getCenter(card).dx, greaterThan(tester.getCenter(second).dx));
    await tester.pumpWidget(const SizedBox.shrink());
    await _pump(tester, reset: false);
    expect(
      tester.getCenter(first).dx,
      greaterThan(tester.getCenter(second).dx),
    );
    await tester.drag(
      first,
      tester.getCenter(second) - tester.getCenter(first),
    );
    await tester.pumpAndSettle();
    expect(tester.getCenter(first).dx, lessThan(tester.getCenter(second).dx));
  });

  testWidgets('guarda el orden del tablero por usuario', (tester) async {
    await _pump(tester);
    await tester.tap(find.byTooltip('Ordenar columnas'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byIcon(Icons.drag_handle).first,
      const Offset(0, 130),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    final order = prefs.getStringList('crm.prospectos.columns.42')!;
    expect(order.first, 'withoutRequirement');
    expect(order.toSet(), hasLength(6));
  });

  testWidgets('el botón de ayuda abre el recorrido guiado completo', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(
      find.byTooltip('Recorrido guiado: cómo se usa Prospectos'),
    );
    await _settle(tester);

    expect(find.text('Bienvenido a Prospectos'), findsOneWidget);
    expect(find.textContaining('Prospectos · 1 de'), findsOneWidget);
    expect(find.text('Anterior'), findsNothing);
    await _next(tester);
    expect(find.text('Nuevo prospecto'), findsWidgets);
    await tester.tap(find.text('Anterior'));
    await _settle(tester);
    expect(find.text('Bienvenido a Prospectos'), findsOneWidget);

    // Recorre todo hasta el final: cambia de vista sola y termina.
    var guard = 0;
    while (find.text('Terminar').evaluate().isEmpty && guard++ < 60) {
      await _next(tester);
      if (find.text('Lista').evaluate().isNotEmpty &&
          find.textContaining('tabla').evaluate().isNotEmpty) {
        expect(
          find.textContaining(
            RegExp('prospectos / lista', caseSensitive: false),
          ),
          findsOneWidget,
        );
      }
    }
    expect(find.text('¡Listo!'), findsOneWidget);
    await tester.tap(find.text('Terminar'));
    await tester.pumpAndSettle();
    expect(find.text('¡Listo!'), findsNothing);
    expect(
      find.textContaining(RegExp('prospectos / kanban', caseSensitive: false)),
      findsOneWidget,
    );
  });

  testWidgets('Esc sale del recorrido y las flechas avanzan', (tester) async {
    await _pump(tester);
    await tester.tap(
      find.byTooltip('Recorrido guiado: cómo se usa Prospectos'),
    );
    await _settle(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await _settle(tester);
    expect(find.textContaining('Prospectos · 2 de'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.textContaining('Prospectos · '), findsNothing);
  });

  testWidgets('una parada sin elemento visible sale al centro', (
    tester,
  ) async {
    final missing = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showGuidedTour(
              context,
              name: 'Prueba',
              stops: [
                TourStop(title: 'Sin destino', body: 'x', target: missing),
              ],
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await _settle(tester);
    expect(find.text('Sin destino'), findsOneWidget);
    expect(find.text('Terminar'), findsOneWidget);
  });
}
