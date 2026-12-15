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
import 'package:nereus_app/features/crm/presentation/prospectos_screen.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

void main() {
  testWidgets('empty prospectos offers Nuevo prospecto', (tester) async {
    await _pump(tester, _AdminSession.new);
    expect(find.text('Nuevo prospecto'), findsWidgets);
    expect(find.text('Sin prospectos'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Nuevo prospecto').first);
    await tester.pumpAndSettle();
    expect(find.text('Nombre'), findsOneWidget);
  });

  testWidgets('a reloaded session without a role still offers create', (tester) async {
    await _pump(tester, _TokenSession.new);
    expect(find.text('Nuevo prospecto'), findsWidgets);
  });

  testWidgets('editar carga el detalle y conserva las notas', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_AdminSession.new),
          // El listado del API no trae `notes`.
          leadsProvider.overrideWith(
            (ref) async => const [LeadItem(id: 'l1', firstName: 'Ana')],
          ),
          crmRepositoryProvider.overrideWithValue(_DetailRepo()),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const ProspectosScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();

    expect(find.text('Llamar después de cosecha'), findsOneWidget);
  });

  testWidgets('a client does not see create', (tester) async {
    await _pump(tester, _ClientSession.new);
    expect(find.text('Nuevo prospecto'), findsNothing);
    expect(find.text('Sin prospectos'), findsOneWidget);
  });

  testWidgets('muestra el requerimiento guardado en la tarjeta', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_AdminSession.new),
          leadsProvider.overrideWith(
            (ref) async => const [
              LeadItem(
                id: 'l1',
                firstName: 'Ana',
                requirementOutcome: 'with_requirement',
                requirementText: 'Telemetría en 3 pozos',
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

    expect(find.text('Requerimiento: Telemetría en 3 pozos'), findsOneWidget);
  });

  testWidgets('calificar avisa y cambia el estado a cualificado', (
    tester,
  ) async {
    final repo = _StatusRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_AdminSession.new),
          crmRepositoryProvider.overrideWithValue(repo),
          leadsProvider.overrideWith(
            (ref) async => const [
              LeadItem(
                id: 'l1',
                firstName: 'Ana',
                status: 'CONTACTED',
                requirementOutcome: 'with_requirement',
                requirementText: 'Telemetría en 3 pozos',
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

    await tester.tap(find.text('Calificar'));
    await tester.pumpAndSettle();

    expect(repo.statuses, ['QUALIFIED']);
    expect(find.text('Prospecto calificado.'), findsOneWidget);
  });

  testWidgets('calificar sin requerimiento avisa y no cambia el estado', (
    tester,
  ) async {
    final repo = _StatusRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_AdminSession.new),
          crmRepositoryProvider.overrideWithValue(repo),
          leadsProvider.overrideWith(
            (ref) async => const [
              LeadItem(id: 'l1', firstName: 'Ana', status: 'CONTACTED'),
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

    await tester.tap(find.text('Calificar'));
    await tester.pumpAndSettle();

    expect(repo.statuses, isEmpty);
    expect(
      find.text(
        'Registra el requerimiento del prospecto antes de calificarlo.',
      ),
      findsOneWidget,
    );
  });
}

class _StatusRepo extends CrmRepository {
  _StatusRepo() : super(dio: Dio());

  final statuses = <String>[];

  @override
  Future<void> setLeadStatus({
    required String id,
    required String status,
    String? noRequirementReason,
  }) async {
    statuses.add(status);
  }
}

class _DetailRepo extends CrmRepository {
  _DetailRepo() : super(dio: Dio());

  @override
  Future<LeadItem> lead(String id) async => const LeadItem(
        id: 'l1',
        firstName: 'Ana',
        notes: 'Llamar después de cosecha',
      );
}

Future<void> _pump(WidgetTester tester, Session Function() create) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionProvider.overrideWith(create),
        leadsProvider.overrideWith((ref) async => const []),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const ProspectosScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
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

class _TokenSession extends Session {
  @override
  FutureOr<AuthSession> build() => const AuthSession(token: 't');
}

class _ClientSession extends Session {
  @override
  FutureOr<AuthSession> build() => const AuthSession(
        token: 't',
        branchId: '1',
        branches: [BranchAssignment(branchId: 1, roleCode: 'CL')],
      );
}
