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
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';

void main() {
  testWidgets('empty prospectos offers Nuevo prospecto', (tester) async {
    await _pump(tester, _AdminSession.new);
    expect(find.text('Nuevo prospecto'), findsWidgets);
    expect(find.text('Sin prospectos'), findsOneWidget);

    await tester.tap(
      find.widgetWithText(FilledButton, 'Nuevo prospecto').first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Nombre'), findsOneWidget);
  });

  testWidgets('la vista sale de la URL y la miga de pan la nombra', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_AdminSession.new),
          leadsProvider.overrideWith((ref, range) async => const []),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const ProspectosScreen(vista: 'agenda'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('VENTA / PROSPECTOS / AGENDA'), findsOneWidget);

    await tester.tap(find.text('Calendario'));
    await tester.pumpAndSettle();
    expect(find.text('VENTA / PROSPECTOS / CALENDARIO'), findsOneWidget);
  });

  testWidgets('a reloaded session without a role still offers create', (
    tester,
  ) async {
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
            (ref, range) async => const [LeadItem(id: 'l1', firstName: 'Ana')],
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
    await _showList(tester);

    await tester.tap(find.byTooltip('Editar prospecto'));
    await tester.pumpAndSettle();

    // El formulario es largo: las notas quedan al final.
    await tester.drag(find.byType(ListView).last, const Offset(0, -900));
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
            (ref, range) async => [
              LeadItem(
                id: 'l1',
                firstName: 'Ana',
                requirementOutcome: 'with_requirement',
                requirementText: 'Telemetría en 3 pozos',
                requirementDueDate: DateTime(2026, 12, 20),
                requirementAssignedToName: 'Martín Soto',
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
    await _showList(tester);

    // La tabla muestra vencimiento y responsable; el texto va en la ficha.
    expect(find.text('20-12-2026'), findsOneWidget);
    expect(find.text('Martín Soto'), findsOneWidget);
  });

  testWidgets('no ofrece Calificar: el requerimiento basta para convertir', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_AdminSession.new),
          leadsProvider.overrideWith(
            (ref, range) async => const [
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
    await _showList(tester);

    expect(find.text('Calificar'), findsNothing);
    await tester.tap(find.byTooltip('Acciones del prospecto').first);
    await tester.pumpAndSettle();
    expect(find.text('Convertir en cliente'), findsOneWidget);
  });

  testWidgets('registrar requerimiento envía el responsable elegido', (
    tester,
  ) async {
    final repo = _RegisterRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_AdminSession.new),
          crmRepositoryProvider.overrideWithValue(repo),
          kildeTeamProvider.overrideWith(
            (ref) async => const [
              KildeMember(userId: '7', name: 'Martín Soto'),
            ],
          ),
          leadsProvider.overrideWith(
            (ref, range) async => const [LeadItem(id: 'l1', firstName: 'Ana')],
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const ProspectosScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _showList(tester);

    await tester.tap(find.byTooltip('Acciones del prospecto').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Registrar acción'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Acción'),
      'Telemetría en 3 pozos',
    );
    await tester.tap(find.text('Yo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Martín Soto').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(repo.requirementText, 'Telemetría en 3 pozos');
    expect(repo.assigneeId, '7');
  });
}

class _RegisterRepo extends CrmRepository {
  _RegisterRepo() : super(dio: Dio());

  String? requirementText;
  String? assigneeId;

  @override
  Future<LeadItem> registerContact({
    required String leadId,
    required String channel,
    required String outcome,
    String? requirementText,
    String? priority,
    String? reason,
    DateTime? requirementDueDate,
    String? requirementAssignedToId,
  }) async {
    this.requirementText = requirementText;
    assigneeId = requirementAssignedToId;
    return const LeadItem(id: 'l1', firstName: 'Ana');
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

Future<void> _showList(WidgetTester tester) async {
  await tester.tap(find.text('Lista'));
  await tester.pumpAndSettle();
}

Future<void> _pump(WidgetTester tester, Session Function() create) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionProvider.overrideWith(create),
        leadsProvider.overrideWith((ref, range) async => const []),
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
