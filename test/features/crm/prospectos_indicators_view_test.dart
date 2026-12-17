import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/motion.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/auth/domain/session_models.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/weekly_summary.dart';
import 'package:nereus_app/features/crm/presentation/prospectos_screen.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

void _size(WidgetTester tester, double width) {
  tester.view
    ..physicalSize = Size(width, 1000)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _openIndicators(WidgetTester tester, List<LeadItem> leads) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionProvider.overrideWith(_AdminSession.new),
        leadsProvider.overrideWith((ref, range) async => leads),
        weeklySummaryProvider.overrideWith(
          (ref, days) async => WeeklySummary.fromJson(const {
            'period_days': 30,
          }),
        ),
      ],
      // Las olas de la cabecera corren en bucle; sin efectos, el árbol
      // se asienta y pumpAndSettle termina.
      child: MotionScope(
        mode: EffectsMode.off,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const ProspectosScreen(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Indicadores').first);
  await tester.pumpAndSettle();
}

void main() {
  final leads = [
    LeadItem.fromJson({
      'id': 'l1',
      'first_name': 'Ana',
      'status': 'NEW',
      'priority': 'URGENT',
      'source': {'id': 's1', 'name': 'Web'},
      'created': '2026-12-14T08:00:00',
    }),
    LeadItem.fromJson({
      'id': 'l2',
      'first_name': 'Beto',
      'status': 'NEW',
      'priority': 'NORMAL',
      'source': {'id': 's2', 'name': 'Feria'},
      'requirement_outcome': 'with_requirement',
      'requirement_due_date': '2026-12-01',
      'last_contact_at': '2026-12-02T10:00:00',
      'created': '2026-12-01T08:00:00',
    }),
  ];

  testWidgets('muestra las tarjetas de Indicadores en escritorio', (
    tester,
  ) async {
    _size(tester, 1440);
    await _openIndicators(tester, leads);
    expect(find.text('Embudo'), findsOneWidget);
    expect(find.text('Evolución semanal'), findsOneWidget);
    expect(find.text('Por origen'), findsOneWidget);
    expect(find.text('Por urgencia'), findsOneWidget);
    expect(
      find.text('Antigüedad de requerimientos abiertos'),
      findsOneWidget,
    );
    expect(find.text('Vencidos'), findsWidgets);
  });

  testWidgets('tocar una barra filtra los demás y el chip lo limpia', (
    tester,
  ) async {
    _size(tester, 1440);
    await _openIndicators(tester, leads);

    await tester.tap(find.text('Web').first);
    await tester.pumpAndSettle();
    // El panel del grupo se abre con sus prospectos.
    expect(find.text('Ana'), findsOneWidget);
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();

    expect(find.text('Limpiar filtro'), findsOneWidget);
    await tester.tap(find.text('Limpiar filtro'));
    await tester.pumpAndSettle();
    expect(find.text('Limpiar filtro'), findsNothing);
  });

  testWidgets('en móvil las tarjetas quedan apiladas sin desbordes', (
    tester,
  ) async {
    _size(tester, 390);
    await _openIndicators(tester, leads);
    expect(find.text('Embudo'), findsOneWidget);
    expect(find.text('Por etapa'), findsOneWidget);
  });
}

class _AdminSession extends Session {
  @override
  FutureOr<AuthSession> build() => const AuthSession(
    token: 't',
    branchId: '1',
    enabledApps: ['customers'],
    branches: [BranchAssignment(branchId: 1, roleCode: 'ADM')],
  );
}
