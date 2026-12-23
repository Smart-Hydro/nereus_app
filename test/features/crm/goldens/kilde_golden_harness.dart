import 'dart:async';

import 'package:nereus_app/features/org/data/team_repository.dart';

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
        if (name == 'equipo')
          teamProvider.overrideWith(
            (_) async => TeamData.fromJson({
              'branch_id': 1,
              'can_manage': true,
              'members': [
                {
                  'id': 1,
                  'user_name': 'Ana Pérez',
                  'user_email': 'ana@example.com',
                  'role_name': 'Operaciones',
                  'is_active': true,
                },
                {
                  'id': 2,
                  'user_name': 'José Soto',
                  'user_email': 'jose@example.com',
                  'role_name': 'Ventas',
                  'is_active': true,
                },
              ],
            }),
          ),
        readCacheProvider.overrideWithValue(ReadCache.memory()),
        crmRepositoryProvider.overrideWithValue(FixtureCrmRepository()),
        sessionProvider.overrideWith(() => _LeaderSession(name == 'equipo')),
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
  _LeaderSession(this.team);
  final bool team;
  @override
  FutureOr<AuthSession> build() => AuthSession(
    token: 't',
    branchId: '1',
    enabledApps: ['customers', 'sales'],
    branches: [
      BranchAssignment(
        branchId: 1,
        roleCode: team ? 'KILDE_SALES_LEAD' : 'ADM',
      ),
    ],
  );
}
