import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/crm/domain/lead_pending.dart';
import 'package:nereus_app/features/crm/domain/weekly_summary.dart';
import 'package:nereus_app/features/crm/presentation/my_pending_screen.dart';
import 'package:nereus_app/features/crm/presentation/weekly_summary_screen.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

void main() {
  group('Mis pendientes', () {
    testWidgets('sin pendientes muestra el estado vacío', (tester) async {
      await _pump(
        tester,
        const MyPendingScreen(),
        overrides: [myPendingProvider.overrideWith((ref) async => const [])],
      );
      expect(find.text('No tienes requerimientos pendientes'), findsOneWidget);
    });

    testWidgets('un error ofrece Reintentar', (tester) async {
      await _pump(
        tester,
        const MyPendingScreen(),
        overrides: [
          myPendingProvider.overrideWith((ref) async => throw StateError('x')),
        ],
      );
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets('agrupa vencidos arriba y por prioridad', (tester) async {
      await _pump(
        tester,
        const MyPendingScreen(),
        overrides: [
          myPendingProvider.overrideWith(
            (ref) async => const [
              LeadPendingItem(
                id: '1',
                name: 'Ana',
                priority: 'NORMAL',
              ),
              LeadPendingItem(
                id: '2',
                name: 'Beto',
                priority: 'URGENT',
                isOverdue: true,
              ),
              LeadPendingItem(id: '3', name: 'Carla', priority: 'HIGH'),
            ],
          ),
        ],
      );
      expect(find.text('Vencidos (1)'), findsOneWidget);
      expect(find.text('Alta (1)'), findsOneWidget);
      expect(find.text('Normal (1)'), findsOneWidget);
      expect(find.text('Urgente (0)'), findsNothing);
    });
  });

  group('Resumen semanal', () {
    testWidgets('muestra las métricas con su ayuda', (tester) async {
      await _pump(
        tester,
        const WeeklySummaryScreen(),
        overrides: [
          weeklySummaryProvider.overrideWith(
            (ref, days) async => WeeklySummary(
              days: days,
              contacts: 14,
              conversionRatePct: 12,
            ),
          ),
        ],
      );
      expect(find.text('Contactos'), findsOneWidget);
      expect(find.text('14'), findsOneWidget);
      expect(find.text('12 %'), findsOneWidget);
      expect(find.text('—'), findsWidgets);
    });

    testWidgets('si el endpoint no existe muestra error con Reintentar', (
      tester,
    ) async {
      await _pump(
        tester,
        const WeeklySummaryScreen(),
        overrides: [
          weeklySummaryProvider.overrideWith(
            (ref, days) async => throw StateError('404'),
          ),
        ],
      );
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.text('Contactos'), findsNothing);
    });
  });
}

Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  required List<Override> overrides,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(theme: AppTheme.light(), home: screen),
    ),
  );
  await tester.pumpAndSettle();
}
