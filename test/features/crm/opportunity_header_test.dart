import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/cache/read_cache.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/auth/domain/session_models.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/data/fixture_crm_repository.dart';
import 'package:nereus_app/features/crm/presentation/opportunity_screen.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

class _Session extends Session {
  @override
  FutureOr<AuthSession> build() => const AuthSession(
    token: 't',
    branchId: '1',
    enabledApps: ['customers', 'sales'],
    branches: [BranchAssignment(branchId: 1, roleCode: 'ADM')],
  );
}

Future<void> _pump(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        readCacheProvider.overrideWithValue(ReadCache.memory()),
        crmRepositoryProvider.overrideWithValue(FixtureCrmRepository()),
        sessionProvider.overrideWith(_Session.new),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light(),
        routerConfig: GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) =>
                  const OpportunityScreen(opportunityId: 'opp-3'),
            ),
            GoRoute(path: '/:rest(.*)', builder: (_, _) => const SizedBox()),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('en móvil el encabezado deja Editar y un menú Más', (
    tester,
  ) async {
    await _pump(tester, const Size(390, 844));
    expect(tester.takeException(), isNull);
    expect(find.widgetWithText(FilledButton, 'Editar'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Ficha 360'), findsNothing);
    expect(
      find.widgetWithText(OutlinedButton, 'Derivar a Strøm'),
      findsNothing,
    );

    await tester.tap(find.byTooltip('Más acciones'));
    await tester.pumpAndSettle();
    expect(find.text('Ficha 360 del cliente'), findsOneWidget);
    expect(find.text('Nueva consulta técnica'), findsOneWidget);
    expect(find.text('Eliminar oportunidad'), findsOneWidget);
  });

  testWidgets('en escritorio quedan visibles las acciones frecuentes', (
    tester,
  ) async {
    await _pump(tester, const Size(1440, 900));
    expect(tester.takeException(), isNull);
    expect(find.widgetWithText(OutlinedButton, 'Ficha 360'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Editar'), findsOneWidget);

    await tester.tap(find.byTooltip('Más acciones'));
    await tester.pumpAndSettle();
    expect(find.text('Nueva consulta técnica'), findsOneWidget);
    expect(find.text('Ficha 360 del cliente'), findsNothing);
  });
}
