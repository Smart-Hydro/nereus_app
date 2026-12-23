import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/crm/presentation/lead_form.dart';
import 'package:nereus_app/features/catalog/providers/journey_providers.dart';
import 'package:nereus_app/features/devices/providers/devices_provider.dart';
import 'package:nereus_app/features/auth/domain/session_models.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/data/fixture_crm_repository.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_board.dart';
import 'package:nereus_app/features/crm/domain/lead_calendar.dart';
import 'package:nereus_app/features/crm/domain/lead_funnel.dart';
import 'package:nereus_app/features/crm/domain/lead_pending.dart';
import 'package:nereus_app/features/crm/domain/lead_performance.dart';
import 'package:nereus_app/features/crm/domain/weekly_summary.dart';
import 'package:nereus_app/features/crm/presentation/lead_source_editor.dart';
import 'package:nereus_app/features/crm/presentation/prospectos_screen.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/crm_refresh.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';

/// Cuenta cuántas veces se vuelve a pedir cada dato.
class _Repo extends FixtureCrmRepository {
  final calls = <String, int>{};

  void _hit(String key) => calls[key] = (calls[key] ?? 0) + 1;

  @override
  Future<List<LeadItem>> leads({
    String? createdFrom,
    String? createdTo,
    String? status,
    String? search,
    String? sourceId,
    bool agenda = false,
  }) {
    _hit('lista');
    return super.leads(createdFrom: createdFrom, createdTo: createdTo);
  }

  @override
  Future<List<LeadSourceItem>> leadSources() {
    _hit('origenes');
    return super.leadSources();
  }

  @override
  Future<LeadPerformance> leadPerformance(String id) {
    _hit('rendimiento');
    return super.leadPerformance(id);
  }

  @override
  Future<List<LeadCalendarEvent>> calendarEvents({
    required String from,
    required String to,
    String? leadId,
  }) {
    _hit('agenda');
    return super.calendarEvents(from: from, to: to, leadId: leadId);
  }

  @override
  Future<CrmDashboardSummary> summary({String? start, String? end}) {
    _hit('resumen');
    return super.summary();
  }

  @override
  Future<KildeIndicators> kildeIndicators() {
    _hit('indicadores');
    return super.kildeIndicators();
  }

  @override
  Future<LeadFunnel> leadFunnel({String? createdFrom, String? createdTo}) {
    _hit('embudo');
    return super.leadFunnel(createdFrom: createdFrom, createdTo: createdTo);
  }

  @override
  Future<WeeklySummary> weeklySummary({int days = 7}) {
    _hit('semanal');
    return super.weeklySummary(days: days);
  }

  @override
  Future<List<LeadPendingItem>> myPending() {
    _hit('pendientes');
    return super.myPending();
  }

  @override
  Future<List<FollowUpItem>> todayActivities() {
    _hit('hoy');
    return super.todayActivities();
  }

  @override
  Future<List<OpportunityItem>> opportunities({
    String? clientId,
    String? stageId,
    String? search,
  }) {
    _hit('pipeline');
    return super.opportunities(clientId: clientId);
  }
}

const _all = [
  'lista',
  'origenes',
  'rendimiento',
  'agenda',
  'resumen',
  'indicadores',
  'embudo',
  'semanal',
  'pendientes',
  'hoy',
  'pipeline',
];

/// Mantiene vivos todos los datos derivados, como si sus vistas estuvieran
/// abiertas.
class _Watchers extends ConsumerWidget {
  const _Watchers({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(leadSourcesProvider);
    ref.watch(leadPerformanceProvider('x'));
    ref.watch(
      calendarEventsProvider((
        from: '2026-01-01',
        to: '2026-12-31',
        leadId: null,
      )),
    );
    ref.watch(crmSummaryProvider);
    ref.watch(kildeIndicatorsProvider);
    ref.watch(leadFunnelProvider((from: null, to: null)));
    ref.watch(weeklySummaryProvider(7));
    ref.watch(myPendingProvider);
    ref.watch(todayActivitiesProvider);
    ref.watch(opportunitiesProvider());
    return child;
  }
}

class _Session extends Session {
  @override
  FutureOr<AuthSession> build() => const AuthSession(
    token: 't',
    branchId: '1',
    enabledApps: ['customers'],
    branches: [BranchAssignment(branchId: 1, roleCode: 'ADM')],
  );
}

const _andres = 'Andrés Valenzuela';

Future<_Repo> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = _Repo();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionProvider.overrideWith(_Session.new),
        crmRepositoryProvider.overrideWithValue(repo),
        kildeTeamProvider.overrideWith((ref) async => const []),
        customerClientsProvider.overrideWith((ref) async => const []),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const _Watchers(child: ProspectosScreen()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

/// Ejecuta [action] y exige que todo dato vivo se haya vuelto a pedir.
Future<void> _expectRefresh(
  _Repo repo,
  Future<void> Function() action,
) async {
  final before = Map.of(repo.calls);
  await action();
  for (final key in _all) {
    expect(
      repo.calls[key] ?? 0,
      greaterThan(before[key] ?? 0),
      reason: 'No se actualizó: $key',
    );
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Abre el menú de la tarjeta de [name] y elige [option].
Future<void> _menu(WidgetTester tester, String name, String option) async {
  final card = find.ancestor(
    of: find.text(name),
    matching: find.byKey(const ValueKey('lead-card')),
  );
  await _tap(
    tester,
    find.descendant(
      of: card,
      matching: find.byTooltip('Acciones del prospecto'),
    ),
  );
  await _tap(tester, find.text(option).last);
}

void main() {
  testWidgets('crear prospecto refresca todo y aparece', (tester) async {
    final repo = await _pump(tester);
    await _expectRefresh(repo, () async {
      await _tap(tester, find.text('Nuevo prospecto').first);
      await tester.enterText(
        find.widgetWithText(TextField, 'Nombre'),
        'Zoe',
      );
      await tester.scrollUntilVisible(
        find.text('Crear'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(LeadForm),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      // El formulario creció: el botón queda bajo el pliegue de la hoja.
      tester
          .widget<FilledButton>(
            find.ancestor(
              of: find.text('Crear'),
              matching: find.byType(FilledButton),
            ),
          )
          .onPressed!();
      await tester.pumpAndSettle();
    });
    expect(find.text('Zoe'), findsOneWidget);
  });

  testWidgets('editar prospecto refresca todo', (tester) async {
    final repo = await _pump(tester);
    await _expectRefresh(repo, () async {
      await _menu(tester, _andres, 'Editar');
      await tester.enterText(
        find.widgetWithText(TextField, 'Nombre'),
        'Andrea',
      );
      await _tap(tester, find.text('Guardar'));
    });
    expect(find.text('Andrea Valenzuela'), findsOneWidget);
  });

  testWidgets('requerimiento desde la ficha la actualiza', (tester) async {
    final repo = await _pump(tester);
    await _tap(tester, find.text(_andres));
    await _expectRefresh(repo, () async {
      await _tap(tester, find.text('Registrar acción'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Acción'),
        'Cambio de sensor',
      );
      await _tap(tester, find.text('Guardar'));
    });
    expect(
      find.text('Define una fecha y prepara la propuesta'),
      findsOneWidget,
    );
    await _tap(tester, find.text('Historial'));
    expect(find.text('Cambio de sensor'), findsOneWidget);
  });

  testWidgets('prioridad desde la ficha refresca todo', (tester) async {
    final repo = await _pump(tester);
    await _tap(tester, find.text(_andres));
    await _expectRefresh(
      repo,
      () => _tap(tester, find.byTooltip('Prioridad urgente')),
    );
  });

  testWidgets('mover en el kanban refresca todo', (tester) async {
    final repo = await _pump(tester);
    await _expectRefresh(repo, () async {
      await _menu(tester, _andres, 'Registrar sin acción');
      await tester.enterText(
        find.widgetWithText(TextField, 'Motivo'),
        'Sin presupuesto',
      );
      await _tap(tester, find.text('Guardar'));
    });
  });

  testWidgets('marcar perdido refresca todo', (tester) async {
    final repo = await _pump(tester);
    await _expectRefresh(repo, () async {
      await _menu(tester, _andres, 'Marcar como perdido');
      await tester.enterText(
        find.widgetWithText(TextField, 'Motivo'),
        'No responde',
      );
      await _tap(tester, find.text('Guardar'));
    });
    expect(
      find.descendant(
        of: find.byKey(const ValueKey(LeadColumn.lost)),
        matching: find.text(_andres),
      ),
      findsOneWidget,
    );
  });

  testWidgets('crear oportunidad refresca todo y mueve la tarjeta', (
    tester,
  ) async {
    final repo = await _pump(tester);
    await _expectRefresh(repo, () async {
      await _menu(tester, _andres, 'Crear oportunidad');
      await _tap(tester, find.text('Crear'));
    });
    expect(
      find.descendant(
        of: find.byKey(const ValueKey(LeadColumn.converted)),
        matching: find.text(_andres),
      ),
      findsOneWidget,
    );
  });

  testWidgets('guardar un origen refresca todo', (tester) async {
    final repo = await _pump(tester);
    unawaited(
      showLeadSourceEditor(tester.element(find.byType(ProspectosScreen))),
    );
    await tester.pumpAndSettle();
    await _expectRefresh(repo, () async {
      await tester.enterText(find.byType(TextField).last, 'Feria');
      await _tap(tester, find.text('Guardar'));
    });
  });

  testWidgets('refrescar conserva lo visible mientras llega lo nuevo', (
    tester,
  ) async {
    await _pump(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ProspectosScreen)),
    );
    container.invalidate(leadsProvider);
    container.invalidate(leadDetailProvider);
    await tester.pump();
    expect(find.text(_andres), findsOneWidget);
    await tester.pumpAndSettle();
  });
}
