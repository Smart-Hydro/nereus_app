import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/auth/domain/session_models.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/catalog/providers/journey_providers.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/presentation/pipeline_screen.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

class _Session extends Session {
  @override
  FutureOr<AuthSession> build() => const AuthSession(
    token: 't',
    branchId: '1',
    enabledApps: ['customers'],
    branches: [BranchAssignment(branchId: 1, roleCode: 'ADM')],
  );
}

Future<void> _pump(WidgetTester tester, Size size, int stages) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionProvider.overrideWith(_Session.new),
        customerClientsProvider.overrideWith((ref) async => const []),
        opportunityStagesProvider.overrideWith(
          (ref) async => [
            for (var i = 0; i < stages; i++)
              OpportunityStageItem(id: 's$i', name: 'Etapa $i', order: i),
          ],
        ),
        opportunitiesProvider().overrideWith((ref) async => const []),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const PipelineScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('el ancho se reparte en un número entero de columnas', () {
    for (final available in [390.0, 900.0, 1170.0, 1334.0, 1408.0, 1800.0]) {
      final (:perPage, :width) = pipelineColumnLayout(available, 7);
      final used = perPage * width + (perPage - 1) * 12;
      expect(width, inInclusiveRange(260, 340));
      // Lo que se ve calza justo (o sobra espacio si ya llegó al máximo).
      expect(used, lessThanOrEqualTo(available + 0.01));
      if (width < 340) expect(used, closeTo(available, 0.01));
    }
  });

  for (final size in [const Size(1440, 900), const Size(1366, 768)]) {
    testWidgets('a ${size.width.toInt()} px no queda una columna cortada', (
      tester,
    ) async {
      await _pump(tester, size, 7);
      final columns = find.textContaining('Etapa ');
      expect(columns, findsWidgets);
      final first = tester.getTopLeft(columns.first);
      expect(first.dx, greaterThan(0));
      // Cada columna visible termina dentro de la pantalla.
      for (final element in columns.evaluate()) {
        final box = tester.getRect(find.byWidget(element.widget).first);
        if (box.left < size.width) {
          expect(box.right, lessThanOrEqualTo(size.width));
        }
      }
      expect(find.byTooltip('Etapas siguientes'), findsOneWidget);
      await tester.tap(find.byTooltip('Etapas siguientes'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Etapa 6'), findsWidgets);
    });
  }

  testWidgets('si todas las etapas caben no hay flechas', (tester) async {
    await _pump(tester, const Size(1440, 900), 3);
    expect(find.byTooltip('Etapas siguientes'), findsNothing);
  });
}
