import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/auth/domain/session_models.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/data/fixture_crm_repository.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_records.dart';
import 'package:nereus_app/features/crm/domain/lead_requirement.dart';
import 'package:nereus_app/features/crm/domain/sales_cycle.dart';
import 'package:nereus_app/features/crm/presentation/lead_file_dialog.dart';
import 'package:nereus_app/features/crm/presentation/prospectos_map.dart';
import 'package:nereus_app/features/crm/presentation/prospectos_screen.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';

class _Session extends Session {
  @override
  FutureOr<AuthSession> build() => const AuthSession(
    token: 't',
    branchId: '1',
    enabledApps: ['customers'],
    branches: [BranchAssignment(branchId: 1, roleCode: 'KILDE_SALES_LEAD')],
  );
}

Future<FixtureCrmRepository> _pump(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = FixtureCrmRepository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionProvider.overrideWith(_Session.new),
        crmRepositoryProvider.overrideWithValue(repo),
        kildeTeamProvider.overrideWith((ref) async => const []),
        leadMapTilesProvider.overrideWithValue(() => const SizedBox.shrink()),
        leadFilePickerProvider.overrideWithValue(
          () async => (name: 'plano.pdf', bytes: Uint8List.fromList([1, 2])),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const ProspectosScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('ciclo de venta', () {
    const withRequirement = LeadItem(
      id: 'l',
      firstName: 'Ana',
      requirementOutcome: 'with_requirement',
    );
    const item = LeadRequirementItem(id: 'r', outcome: 'with_requirement');

    test('avanza según los datos reales', () {
      expect(
        salesCycle(const LeadItem(id: 'l', firstName: 'Ana')).current,
        SalesStep.requerimiento,
      );
      expect(salesCycle(withRequirement).current, SalesStep.oportunidad);
      final quoted = salesCycle(
        withRequirement.withOpportunity(),
        quoteStatuses: ['accepted'],
      );
      expect(quoted.current, SalesStep.cliente);
      expect(quoted.states[SalesStep.aceptada], SalesStepState.done);
    });

    test('un requerimiento que no procede vuelve a quedar pendiente', () {
      final cycle = salesCycle(
        withRequirement,
        history: [item.withClose(result: 'no_procede', reason: 'x')],
      );
      expect(cycle.current, SalesStep.requerimiento);
    });
  });

  test('valida tipo y tamaño antes de subir', () {
    expect(leadFileProblem('a.exe', 10), isNotNull);
    expect(leadFileProblem('a.PDF', leadFileMaxBytes + 1), isNotNull);
    expect(leadFileProblem('a.PDF', 10), isNull);
  });

  testWidgets('el buscador de archivos abre y avisa si no hay', (tester) async {
    await _pump(tester, const Size(390, 844));
    await _tap(tester, find.byTooltip('Buscar archivos'));
    expect(find.text('No encontramos archivos.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(1440, 900), Size(1366, 768), Size(390, 844)]) {
    testWidgets('mapa: ranking y aviso sin región en ${size.width}', (
      tester,
    ) async {
      await _pump(tester, size);
      await _tap(tester, find.text('Mapa'));
      expect(find.text('Ranking de regiones'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('sin región'), findsWidgets);
    });

    testWidgets('ficha: cierra, anota y adjunta en ${size.width}', (
      tester,
    ) async {
      final repo = await _pump(tester, size);
      final lead = await repo.lead('lead-1');
      await _tap(tester, find.text('Lista'));
      await _tap(tester, find.text(lead.name).first);
      expect(find.text('Ciclo de venta'), findsOneWidget);

      // El resultado se elige en la tarjeta; el diálogo ya lo trae marcado.
      await _tap(tester, find.widgetWithText(OutlinedButton, 'No procede'));
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'No procede'))
            .selected,
        isTrue,
      );
      await _tap(
        tester,
        find.widgetWithText(FilledButton, 'Cerrar acción'),
      );
      expect(find.text('Escribe el motivo'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'Sin presupuesto');
      await _tap(
        tester,
        find.widgetWithText(FilledButton, 'Cerrar acción'),
      );
      final history = await repo.leadRequirements('lead-1');
      expect(history.items.first.closeResult, 'no_procede');

      await _tap(tester, find.widgetWithText(Tab, 'Notas'));
      await tester.enterText(find.byType(TextField).last, 'Llamar el lunes');
      await _tap(tester, find.text('Guardar nota'));
      expect(find.text('Llamar el lunes'), findsOneWidget);
      await _tap(tester, find.byTooltip('Fijar'));
      expect(find.textContaining('Fijada'), findsOneWidget);

      await _tap(tester, find.widgetWithText(Tab, 'Archivos'));
      await _tap(tester, find.text('Subir archivo'));
      await _tap(tester, find.text('Elegir archivo'));
      await _tap(tester, find.widgetWithText(ActionChip, 'plano'));
      await _tap(tester, find.widgetWithText(FilledButton, 'Subir'));
      expect(find.text('plano.pdf'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
