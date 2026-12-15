import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/cache/read_cache.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/crm/data/fixture_crm_repository.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/presentation/kilde_screens.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

class _FlakyRepository extends FixtureCrmRepository {
  bool failing = true;
  int teamCalls = 0;
  int todayCalls = 0;

  DioException _down() => DioException(
    requestOptions: RequestOptions(path: '/x'),
    type: DioExceptionType.connectionError,
  );

  @override
  Future<List<KildeMember>> kildeTeam() async {
    teamCalls++;
    if (failing) throw _down();
    return super.kildeTeam();
  }

  @override
  Future<List<FollowUpItem>> todayActivities() async {
    todayCalls++;
    if (failing) throw _down();
    return super.todayActivities();
  }
}

Future<void> _pump(WidgetTester tester, _FlakyRepository repo) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        readCacheProvider.overrideWithValue(ReadCache.memory()),
        crmRepositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light(),
        routerConfig: GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (_, __) => const KildeTeamScreen(),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Equipo y Mi día muestran el error y Reintentar recarga', (
    tester,
  ) async {
    final repo = _FlakyRepository();
    await _pump(tester, repo);

    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(
      find.text('No pudimos cargar tus actividades de hoy.'),
      findsOneWidget,
    );
    expect(find.text('Reintentar'), findsNWidgets(2));
    // Sin reintentos automáticos escondidos: una sola llamada por pantalla.
    expect(repo.teamCalls, 1);
    expect(repo.todayCalls, 1);

    repo.failing = false;
    await tester.tap(find.text('Reintentar').first);
    await tester.pumpAndSettle();
    expect(repo.todayCalls, 2);
    expect(
      find.text('No pudimos cargar tus actividades de hoy.'),
      findsNothing,
    );

    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(repo.teamCalls, 2);
    expect(find.text('Reintentar'), findsNothing);
  });
}
