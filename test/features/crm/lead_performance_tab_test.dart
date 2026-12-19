import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/auth/domain/session_models.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/data/crm_repository.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_performance.dart';
import 'package:nereus_app/features/crm/presentation/prospectos_screen.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

const _note = 'Mide tiempo y esfuerzo; no incluye costo monetario.';

void main() {
  testWidgets('muestra las métricas del prospecto', (tester) async {
    await _openPerformance(
      tester,
      () async => const LeadPerformance(
        daysOpen: 12,
        contactsCount: 3,
        stage: 'Prospección',
        converted: false,
      ),
    );
    expect(find.text('12 días'), findsOneWidget);
    expect(
      find.textContaining('Estado del prospecto: Prospección'),
      findsOneWidget,
    );
    expect(find.text('Pendiente'), findsOneWidget);
    expect(find.text(_note), findsOneWidget);
  });

  testWidgets('sin datos muestra el estado vacío', (tester) async {
    await _openPerformance(tester, () async => const LeadPerformance());
    expect(
      find.text('Todavía no hay datos de rendimiento para este prospecto.'),
      findsOneWidget,
    );
  });

  testWidgets('un error ofrece Reintentar', (tester) async {
    await _openPerformance(tester, () async {
      throw StateError('sin respuesta');
    });
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.text(_note), findsNothing);
  });

  testWidgets('mientras carga no muestra métricas', (tester) async {
    final never = Completer<LeadPerformance>();
    await _openPerformance(tester, () => never.future, settle: false);
    await tester.pump();
    expect(find.text(_note), findsNothing);
  });

  testWidgets('un rango sin prospectos muestra el estado vacío del rango', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_AdminSession.new),
          leadsProvider.overrideWith(
            (ref, range) async => [
              LeadItem(
                id: 'l1',
                firstName: 'Ana',
                createdAt: DateTime(2020, 1, 2, 12),
              ),
            ],
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const ProspectosScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fechas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hoy'));
    await tester.pumpAndSettle();
    expect(
      find.text('No hay prospectos creados en este rango'),
      findsOneWidget,
    );
    expect(find.text('Quitar rango'), findsOneWidget);
  });
}

Future<void> _openPerformance(
  WidgetTester tester,
  Future<LeadPerformance> Function() performance, {
  bool settle = true,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionProvider.overrideWith(_AdminSession.new),
        leadsProvider.overrideWith(
          (ref, range) async => const [LeadItem(id: 'l1', firstName: 'Ana')],
        ),
        crmRepositoryProvider.overrideWithValue(
          _PerfRepo(performance),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const ProspectosScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Lista'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Ana').first);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Rendimiento'));
  if (settle) await tester.pumpAndSettle();
}

class _PerfRepo extends CrmRepository {
  _PerfRepo(this.performance) : super(dio: Dio());

  final Future<LeadPerformance> Function() performance;

  @override
  Future<LeadPerformance> leadPerformance(String id) => performance();

  @override
  Future<LeadItem> lead(String id) async =>
      const LeadItem(id: 'l1', firstName: 'Ana');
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
