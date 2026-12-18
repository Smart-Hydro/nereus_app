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
import 'package:nereus_app/features/crm/presentation/prospectos_map.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

void main() {
  testWidgets('pipeline groups a deal under its stage', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_AdminSession.new),
          customerClientsProvider.overrideWith((ref) async => const []),
          opportunityStagesProvider.overrideWith(
            (ref) async => const [
              OpportunityStageItem(id: 's1', name: 'Propuesta', order: 2),
            ],
          ),
          opportunitiesProvider().overrideWith(
            (ref) async => const [
              OpportunityItem(
                id: 'op-1',
                title: 'Pozo Nahuen',
                stageId: 's1',
                clientName: 'Agrícola Nahuen',
                estimatedValue: 1500000,
              ),
            ],
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const PipelineScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pozo Nahuen'), findsOneWidget);
    expect(find.text('Propuesta'), findsWidgets);
    expect(find.text(r'$1.500.000'), findsWidgets);
    expect(find.textContaining('{id:'), findsNothing);
  });

  testWidgets('Nueva oportunidad ofrece cliente o prospecto', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_AdminSession.new),
          customerClientsProvider.overrideWith((ref) async => const []),
          leadsProvider((from: null, to: null)).overrideWith(
            (ref) async => const [
              LeadItem(id: 'l1', firstName: 'Ana', company: 'Viña Sur'),
              LeadItem(id: 'l2', firstName: 'Cerrado', status: 'LOST'),
            ],
          ),
          opportunityStagesProvider.overrideWith(
            (ref) async => const [
              OpportunityStageItem(id: 's1', name: 'Prospección', order: 1),
            ],
          ),
          opportunitiesProvider().overrideWith((ref) async => const []),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const PipelineScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nueva oportunidad'));
    await tester.pumpAndSettle();
    expect(find.text('¿Para quién es?'), findsOneWidget);
    expect(find.text('Cliente'), findsOneWidget);

    await tester.tap(find.text('Prospecto'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<LeadItem>));
    await tester.pumpAndSettle();
    expect(find.textContaining('Viña Sur'), findsWidgets);
    expect(find.textContaining('Cerrado'), findsNothing);
  });

  Widget app(Widget home) => ProviderScope(
    overrides: [
      sessionProvider.overrideWith(_AdminSession.new),
      customerClientsProvider.overrideWith((ref) async => const []),
      opportunityStagesProvider.overrideWith(
        (ref) async => const [
          OpportunityStageItem(
            id: 's1',
            name: 'Propuesta',
            order: 2,
            probability: 50,
          ),
        ],
      ),
      opportunitiesProvider().overrideWith(
        (ref) async => [
          const OpportunityItem(
            id: 'op-1',
            title: 'Pozo Nahuen',
            stageId: 's1',
            clientName: 'Agrícola Nahuen',
            estimatedValue: 1500000,
            assignedToName: 'Ana Rojas',
            region: 'NUBLE',
          ),
        ],
      ),
    ],
    child: MaterialApp(theme: AppTheme.light(), home: home),
  );

  testWidgets('la pestaña Indicadores muestra embudo y cifras', (tester) async {
    tester.view.physicalSize = const Size(1440, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(const PipelineScreen(vista: 'indicadores')));
    await tester.pumpAndSettle();
    expect(find.text('Embudo por etapa'), findsOneWidget);
    expect(find.text('En juego'), findsOneWidget);
    expect(find.text('Por responsable'), findsOneWidget);
    expect(find.text('Ana Rojas'), findsOneWidget);
  });

  testWidgets('tocar una barra abre el detalle de oportunidades', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(const PipelineScreen(vista: 'indicadores')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ana Rojas'));
    await tester.pumpAndSettle();
    expect(find.text('Responsable: Ana Rojas'), findsOneWidget);
    expect(find.text('Pozo Nahuen'), findsOneWidget);
  });

  testWidgets('el panel de Filtros deja un chip activo con su ✕', (
    tester,
  ) async {
    await tester.pumpWidget(app(const PipelineScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Filtros'), findsOneWidget);
    await tester.tap(find.text('Filtros'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Solo en curso'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.text('Filtros · 1'), findsOneWidget);
    expect(find.widgetWithText(InputChip, 'Solo en curso'), findsOneWidget);
  });

  testWidgets('cambiar de pestaña alterna Kanban e Indicadores', (
    tester,
  ) async {
    await tester.pumpWidget(app(const PipelineScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Embudo por etapa'), findsNothing);
    await tester.tap(find.text('Indicadores'));
    await tester.pumpAndSettle();
    expect(find.text('Embudo por etapa'), findsOneWidget);
  });

  testWidgets('Indicadores no muestra la etapa oculta Captación', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_AdminSession.new),
          customerClientsProvider.overrideWith((ref) async => const []),
          opportunityStagesProvider.overrideWith(
            (ref) async => const [
              OpportunityStageItem(
                id: 's0',
                name: 'Captación',
                order: 1,
                isVisible: false,
              ),
              OpportunityStageItem(id: 's1', name: 'Levantamiento', order: 2),
            ],
          ),
          opportunitiesProvider().overrideWith(
            (ref) async => const [
              OpportunityItem(
                id: 'a',
                title: 'Oculta',
                stageId: 's0',
                estimatedValue: 100,
              ),
              OpportunityItem(
                id: 'b',
                title: 'Visible',
                stageId: 's1',
                estimatedValue: 200,
              ),
            ],
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const PipelineScreen(vista: 'indicadores'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Captación'), findsNothing);
    expect(find.text('Levantamiento'), findsOneWidget);
    expect(find.textContaining('1 abiertas'), findsOneWidget);
  });

  Widget appMap(Widget home) => ProviderScope(
    overrides: [
      leadMapTilesProvider.overrideWithValue(() => const SizedBox.shrink()),
      sessionProvider.overrideWith(_AdminSession.new),
      customerClientsProvider.overrideWith((ref) async => const []),
      opportunityStagesProvider.overrideWith(
        (ref) async => const [
          OpportunityStageItem(
            id: 's1',
            name: 'Propuesta',
            order: 2,
            probability: 50,
          ),
        ],
      ),
      opportunitiesProvider().overrideWith(
        (ref) async => [
          OpportunityItem(
            id: 'op-1',
            title: 'Pozo Nahuen',
            stageId: 's1',
            clientName: 'Agrícola Nahuen',
            estimatedValue: 1500000,
            region: 'NUBLE',
            nextActionType: 'CALL',
            nextActionAt: DateTime.now()
                .add(const Duration(days: 1))
                .toIso8601String(),
            expectedCloseDate: DateTime.now().toIso8601String().substring(
              0,
              10,
            ),
          ),
        ],
      ),
    ],
    child: MaterialApp(theme: AppTheme.light(), home: home),
  );

  testWidgets('Mapa: oportunidades por región con su detalle', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(appMap(const PipelineScreen(vista: 'mapa')));
    // La burbuja líder pulsa sin parar: no se puede esperar a que se asiente.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Ranking de regiones'), findsOneWidget);
    expect(find.text('Ñuble'), findsWidgets);
    expect(find.textContaining('sin región'), findsNothing);
    expect(find.textContaining('oportunidades'), findsWidgets);
    expect(find.textContaining('1 abiertas'), findsWidgets);
  });

  testWidgets('Calendario: muestra acciones y cierres del período', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(appMap(const PipelineScreen(vista: 'calendario')));
    await tester.pumpAndSettle();
    expect(find.text('Resumen'), findsOneWidget);
    expect(find.text('Acciones agendadas'), findsOneWidget);
    expect(find.text('Cierres estimados'), findsOneWidget);
  });

  testWidgets('Agenda: lista clientes con sus oportunidades', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(appMap(const PipelineScreen(vista: 'agenda')));
    await tester.pumpAndSettle();
    expect(find.text('Agrícola Nahuen'), findsWidgets);
    expect(find.text('Pozo Nahuen'), findsWidgets);
    expect(find.text('Próxima acción'), findsOneWidget);
  });

  testWidgets('el botón de archivos abre el buscador', (tester) async {
    await tester.pumpWidget(appMap(const PipelineScreen()));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Buscar archivos'), findsOneWidget);
  });

  testWidgets('Indicadores ofrece Exportar a Excel y PDF', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(const PipelineScreen(vista: 'indicadores')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exportar'));
    await tester.pumpAndSettle();
    expect(find.text('Excel (.xlsx)'), findsOneWidget);
    expect(find.text('PDF'), findsOneWidget);
  });

  testWidgets('al volver de otra pantalla, el Pipeline queda como estaba', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final show = ValueNotifier(true);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_AdminSession.new),
          customerClientsProvider.overrideWith((ref) async => const []),
          opportunityStagesProvider.overrideWith(
            (ref) async => const [
              OpportunityStageItem(id: 's1', name: 'Propuesta', order: 2),
            ],
          ),
          opportunitiesProvider().overrideWith(
            (ref) async => const [
              OpportunityItem(id: 'a', title: 'Pozo Nahuen', stageId: 's1'),
              OpportunityItem(id: 'b', title: 'Riego Sur', stageId: 's1'),
            ],
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: ValueListenableBuilder<bool>(
            valueListenable: show,
            builder: (_, visible, _) =>
                visible ? const PipelineScreen() : const SizedBox(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Riego');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Indicadores'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kanban'));
    await tester.pumpAndSettle();
    expect(find.text('Pozo Nahuen'), findsNothing);

    // Se abre una oportunidad (la pantalla se va) y se vuelve.
    show.value = false;
    await tester.pumpAndSettle();
    show.value = true;
    await tester.pumpAndSettle();
    expect(find.text('Riego Sur'), findsOneWidget);
    expect(find.text('Pozo Nahuen'), findsNothing);
    expect(find.widgetWithText(TextField, 'Riego'), findsOneWidget);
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
