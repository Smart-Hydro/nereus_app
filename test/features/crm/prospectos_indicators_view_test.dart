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
    LeadItem.fromJson(const {
      'id': 'l1',
      'first_name': 'Ana',
      'status': 'NEW',
      'priority': 'URGENT',
      'source': {'id': 's1', 'name': 'Web'},
      'created': '2026-12-14T08:00:00',
    }),
    LeadItem.fromJson(const {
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
      find.text('Antigüedad de abiertos'),
      findsOneWidget,
    );
    expect(find.text('Vencidos'), findsWidgets);
  });

  testWidgets(
    'tocar una barra abre el detalle y no cambia los demás gráficos',
    (
      tester,
    ) async {
      _size(tester, 1440);
      await _openIndicators(tester, leads);
      final before = find.text('Feria').evaluate().length;

      await tester.tap(find.text('Web').first);
      await tester.pumpAndSettle();
      // El panel explica el indicador y lista sus prospectos con el porcentaje.
      expect(find.text('Ana'), findsOneWidget);
      expect(find.textContaining('50 % de los 2 del rango'), findsOneWidget);
      expect(
        find.textContaining('agrupados por cómo llegaron'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();

      // Ya no existe el filtro cruzado: nada de chip ni "Limpiar filtro", y los
      // demás gráficos siguen mostrando todos sus grupos.
      expect(find.text('Limpiar filtro'), findsNothing);
      expect(find.text('Filtrando por '), findsNothing);
      expect(find.text('Feria').evaluate().length, before);
    },
  );

  testWidgets('tocar una cifra clave muestra los prospectos que la componen', (
    tester,
  ) async {
    _size(tester, 1440);
    await _openIndicators(tester, leads);

    await tester.tap(find.text('Ver detalle ›').first);
    await tester.pumpAndSettle();
    expect(find.text('Prospectos del rango'), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('Beto'), findsOneWidget);
  });

  testWidgets('en móvil las tarjetas quedan apiladas sin desbordes', (
    tester,
  ) async {
    _size(tester, 390);
    await _openIndicators(tester, leads);
    expect(find.text('Embudo'), findsOneWidget);
    // La lista construye bajo demanda: se baja hasta la última tarjeta.
    await tester.dragUntilVisible(
      find.text('Por etapa'),
      find.byType(ListView).first,
      const Offset(0, -300),
    );
    expect(find.text('Por etapa'), findsOneWidget);
    expect(tester.takeException(), isNull);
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
