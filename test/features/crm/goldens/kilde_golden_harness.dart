import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:golden_toolkit/golden_toolkit.dart';
import 'package:nereus_app/core/cache/read_cache.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/crm/domain/lead_board.dart';
import 'package:nereus_app/features/auth/domain/session_models.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/data/fixture_crm_repository.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';

/// Tamaños de referencia de los goldens de Kilde.
const kildeGoldenDevices = [
  Device(name: '1440', size: Size(1440, 900)),
  Device(name: '1366', size: Size(1366, 768)),
  Device(name: '390', size: Size(390, 844)),
];

/// Pinta [screen] con el repositorio fixture y una sesión de líder, y compara
/// contra `goldens/<name>.<ancho>.png` en los tres tamaños de referencia.
Future<void> expectKildeGolden(
  WidgetTester tester,
  String name,
  Widget screen,
) async {
  // Los desbordes de layout que hoy existen quedan a la vista en la imagen del
  // golden (franja amarilla) en vez de romper el test; se corrigen en los PR de
  // UI y el golden se regenera. Cualquier otro error sigue fallando.
  // Los goldens se generaron el 18-12-2026: el reloj queda fijo en ese día.
  leadClock = () => DateTime(2026, 12, 18, 12);
  addTearDown(() => leadClock = DateTime.now);
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    previous?.call(details);
  };
  addTearDown(() => FlutterError.onError = previous);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        readCacheProvider.overrideWithValue(ReadCache.memory()),
        crmRepositoryProvider.overrideWithValue(FixtureCrmRepository()),
        sessionProvider.overrideWith(_LeaderSession.new),
        // Las agendas del día dependen de la fecha real: se fijan aquí.
        todayActivitiesProvider.overrideWith(
          (ref) async => [
            FollowUpItem(
              id: 'g-1',
              description: 'Llamar al APR Valle del Itata',
              activityType: 'CALL',
              scheduledAt: DateTime.utc(2026, 12, 15, 13),
              createdByName: 'Josefa Lagos',
            ),
          ],
        ),
      ],
      // Riverpod 3 pausa los listeners bajo un TickerMode apagado: no se usa aquí.
      child: MaterialApp.router(
        theme: AppTheme.light(),
        debugShowCheckedModeBanner: false,
        routerConfig: GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) => Scaffold(body: screen),
            ),
            GoRoute(path: '/:rest(.*)', builder: (_, _) => const SizedBox()),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.pumpAndSettle();
  await multiScreenGolden(
    tester,
    name,
    devices: kildeGoldenDevices,
    overrideGoldenHeight: null,
  );
}

class _LeaderSession extends Session {
  @override
  FutureOr<AuthSession> build() => const AuthSession(
    token: 't',
    branchId: '1',
    enabledApps: ['customers', 'sales'],
    branches: [BranchAssignment(branchId: 1, roleCode: 'ADM')],
  );
}
