import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/auth/domain/session_models.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/data/fixture_crm_repository.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_board.dart';
import 'package:nereus_app/features/crm/domain/lead_requirement.dart';
import 'package:nereus_app/features/crm/presentation/kanban_column.dart';
import 'package:nereus_app/features/crm/presentation/prospectos_screen.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';

class _Session extends Session {
  @override
  FutureOr<AuthSession> build() => const AuthSession(
    token: 't',
    branchId: '1',
    enabledApps: ['customers'],
    branches: [BranchAssignment(branchId: 1, roleCode: 'ADM')],
  );
}

Future<FixtureCrmRepository> _pump(
  WidgetTester tester, {
  Size size = const Size(1440, 900),
  FixtureCrmRepository? repository,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = repository ?? FixtureCrmRepository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionProvider.overrideWith(_Session.new),
        crmRepositoryProvider.overrideWithValue(repo),
        kildeTeamProvider.overrideWith((ref) async => const []),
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

Finder _column(LeadColumn column) => find.byKey(ValueKey(column));

Finder _inColumn(LeadColumn column, String text) =>
    find.descendant(of: _column(column), matching: find.text(text));

Future<void> _drag(WidgetTester tester, String name, LeadColumn to) async {
  final from = tester.getCenter(find.text(name));
  final target = tester.getCenter(_column(to));
  final gesture = await tester.startGesture(from);
  await gesture.moveBy(const Offset(30, 0));
  await tester.pump();
  await gesture.moveTo(target);
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
}

const _andres = 'Andrés Valenzuela';
const _carmen = 'Carmen Sepúlveda';

void main() {
  // Las tarjetas ordenan y cuentan días contra hoy: se fija un día conocido.
  setUp(() => leadClock = () => DateTime(2026, 12, 18, 12));
  tearDown(() => leadClock = DateTime.now);

  test('los requerimientos cerrados tienen su propia columna', () {
    LeadItem lead({int? open, int? closed, String? outcome}) => LeadItem(
      id: 'l',
      firstName: 'Ana',
      status: 'CONTACTED',
      requirementOutcome: outcome ?? 'with_requirement',
      openRequirements: open,
      closedRequirements: closed,
    );
    expect(leadColumnOf(lead(open: 1, closed: 2)), LeadColumn.withRequirement);
    expect(
      leadColumnOf(lead(open: 0, closed: 2)),
      LeadColumn.closedRequirement,
    );
    // Su último contacto fue "sin requerimiento", pero tuvo y cerró: está al día.
    expect(
      leadColumnOf(lead(open: 0, closed: 1, outcome: 'without_requirement')),
      LeadColumn.closedRequirement,
    );
    // Sin requerimiento es solo el que nunca tuvo uno.
    expect(
      leadColumnOf(lead(open: 0, closed: 0, outcome: 'without_requirement')),
      LeadColumn.withoutRequirement,
    );
    // API sin conteos: manda el resultado del último contacto.
    expect(leadColumnOf(lead()), LeadColumn.withRequirement);

    final closed = lead(open: 0, closed: 1);
    final targets = leadMoveTargets(closed, LeadColumn.closedRequirement);
    expect(targets, contains(LeadColumn.withRequirement));
    expect(targets, isNot(contains(LeadColumn.withoutRequirement)));
    expect(
      leadMoveTargets(lead(open: 1), LeadColumn.withRequirement),
      isNot(contains(LeadColumn.closedRequirement)),
    );
    expect(leadRequirementOverdue(closed), isFalse);
  });

  test('la columna sale del estado, las oportunidades y el resultado', () {
    LeadItem lead(String status, [String? outcome, bool deal = false]) =>
        LeadItem(
          id: 'l',
          firstName: 'Ana',
          status: status,
          requirementOutcome: outcome,
          hasOpportunity: deal,
        );
    expect(leadColumnOf(lead('NEW')), LeadColumn.notContacted);
    expect(leadColumnOf(lead('CONTACTED')), LeadColumn.notContacted);
    expect(
      leadColumnOf(lead('CONTACTED', 'with_requirement')),
      LeadColumn.withRequirement,
    );
    expect(
      leadColumnOf(lead('CONTACTED', 'without_requirement')),
      LeadColumn.withoutRequirement,
    );
    expect(
      leadColumnOf(lead('CONTACTED', 'with_requirement', true)),
      LeadColumn.converted,
    );
    expect(leadColumnOf(lead('CONVERTED')), LeadColumn.converted);
    expect(leadColumnOf(lead('LOST', null, true)), LeadColumn.lost);
    expect(leadColumnOf(lead('ARCHIVED')), LeadColumn.lost);

    for (final column in LeadColumn.values) {
      expect(
        leadMoveTargets(lead('CONTACTED'), column),
        isNot(contains(LeadColumn.notContacted)),
      );
    }
    expect(leadMoveTargets(lead('LOST'), LeadColumn.lost), isEmpty);
    expect(
      leadMoveTargets(lead('CONTACTED', null, true), LeadColumn.converted),
      isEmpty,
    );
    expect(
      LeadItem.fromJson(const {'id': '1', 'has_opportunity': true})
          .hasOpportunity,
      isTrue,
    );
  });

  test('la fecha vence al día siguiente y no en prospectos cerrados', () {
    LeadItem lead({String status = 'CONTACTED'}) => LeadItem(
      id: 'l',
      firstName: 'Ana',
      status: status,
      requirementOutcome: 'with_requirement',
      requirementDueDate: DateTime(2026, 12, 15),
    );
    final sameDay = DateTime(2026, 12, 15, 23);
    final nextDay = DateTime(2026, 12, 16);
    expect(leadRequirementOverdue(lead(), now: sameDay), isFalse);
    expect(leadRequirementOverdue(lead(), now: nextDay), isTrue);
    expect(
      leadRequirementOverdue(lead(status: 'LOST'), now: nextDay),
      isFalse,
    );
  });

  test('días sin contacto: último contacto o creación si nunca hubo', () {
    final now = DateTime(2026, 12, 16, 10);
    final created = DateTime(2026, 12, 1);
    expect(
      leadDaysWithoutContact(
        LeadItem(id: 'l', firstName: 'Ana', createdAt: created),
        now: now,
      ),
      15,
    );
    expect(
      leadDaysWithoutContact(
        LeadItem(
          id: 'l',
          firstName: 'Ana',
          status: 'CONTACTED',
          createdAt: created,
          lastContactAt: DateTime(2026, 12, 14),
        ),
        now: now,
      ),
      2,
    );
    // El listado no trae la fecha del contacto: no se inventa.
    expect(
      leadDaysWithoutContact(
        LeadItem(
          id: 'l',
          firstName: 'Ana',
          status: 'CONTACTED',
          lastContactChannel: 'CALL',
          createdAt: created,
        ),
        now: now,
      ),
      isNull,
    );
    expect(leadInitials('agrícola los robles'), 'AL');
    expect(
      leadLastRequirementLabel(
        const LeadItem(
          id: 'l',
          firstName: 'Ana',
          requirementOutcome: 'without_requirement',
          lastContactChannel: 'CALL',
        ),
      ),
      'Última acción: sin acción',
    );
  });

  testWidgets('kanban por defecto con sus seis columnas y la tarjeta', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.byType(KanbanColumn<LeadItem>), findsNWidgets(6));
    expect(_inColumn(LeadColumn.notContacted, _andres), findsOneWidget);
    expect(_inColumn(LeadColumn.withoutRequirement, _carmen), findsOneWidget);
    expect(
      _inColumn(LeadColumn.withRequirement, 'Martín Soto'),
      findsOneWidget,
    );
    expect(
      _inColumn(LeadColumn.withRequirement, 'Vencida: 01-12-2026'),
      findsOneWidget,
    );
    expect(
      _inColumn(LeadColumn.withRequirement, 'Última acción: Reunión'),
      findsOneWidget,
    );
  });

  testWidgets('cancelar el diálogo no mueve la tarjeta', (tester) async {
    await _pump(tester);

    await _drag(tester, _andres, LeadColumn.withoutRequirement);
    // El diálogo llega con "sin acción" preseleccionado.
    expect(find.text('Nueva acción'), findsOneWidget);
    expect(
      tester
          .widget<SegmentedButton<bool>>(find.byType(SegmentedButton<bool>))
          .selected
          .first,
      isFalse,
    );
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(_inColumn(LeadColumn.notContacted, _andres), findsOneWidget);
  });

  testWidgets('arrastrar y guardar mueve a Con acción', (tester) async {
    await _pump(tester);

    await _drag(tester, _andres, LeadColumn.withRequirement);
    expect(
      tester
          .widget<SegmentedButton<bool>>(find.byType(SegmentedButton<bool>))
          .selected
          .first,
      isTrue,
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Escribe la acción'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Acción'),
      'Sensor de nivel',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(_inColumn(LeadColumn.withRequirement, _andres), findsOneWidget);
  });

  testWidgets('Perdido pide motivo y No contactado no recibe tarjetas', (
    tester,
  ) async {
    await _pump(tester);

    await _drag(tester, _carmen, LeadColumn.notContacted);
    expect(find.byType(AlertDialog), findsNothing);

    await _drag(tester, _carmen, LeadColumn.lost);
    expect(find.text('Marcar como perdido'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Motivo'), 'Precio');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(_inColumn(LeadColumn.lost, _carmen), findsOneWidget);
  });

  testWidgets('con oportunidad no se arrastra ni se marca como perdido', (
    tester,
  ) async {
    await _pump(tester, repository: _LeadsRepo('CONTACTED', deal: true));

    expect(_inColumn(LeadColumn.converted, 'Ana'), findsOneWidget);
    expect(find.byType(Draggable<LeadItem>), findsNothing);
    await tester.tap(find.byTooltip('Acciones del prospecto'));
    await tester.pumpAndSettle();
    expect(find.text('Marcar como perdido'), findsNothing);
    expect(find.text('Editar'), findsOneWidget);

    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lista'));
    await tester.pumpAndSettle();
    expect(find.text('Perdido'), findsNothing);
  });

  test('una oportunidad perdida devuelve el prospecto al tablero', () async {
    final repo = FixtureCrmRepository();
    Future<LeadItem> andres() => repo.lead('lead-3');
    final deal = await repo.createOpportunity(
      title: 'Sensor',
      stageId: 'st-1',
      leadId: 'lead-3',
    );
    expect(leadColumnOf(await andres()), LeadColumn.converted);

    await repo.move(id: deal.id, stageId: 'st-9', lostReasonId: 'lr-1');

    final lead = await andres();
    final column = leadColumnOf(lead);
    expect(column, LeadColumn.notContacted);
    expect(leadMoveTargets(lead, column), contains(LeadColumn.lost));
  });

  testWidgets('si guardar falla desde la ficha, el error y el texto quedan', (
    tester,
  ) async {
    final repo = _FailOnceRepo();
    await _pump(tester, repository: repo);
    await tester.tap(find.text(_andres));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Registrar acción'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Acción'),
      'Sensor de nivel',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    final dialog = find.byType(AlertDialog);
    expect(dialog, findsOneWidget);
    expect(find.text('Sensor de nivel'), findsOneWidget);
    expect(
      find.descendant(
        of: dialog,
        matching: find.text(userFacingErrorMessage(repo.error)),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(dialog, findsNothing);
    await _openHistoryTab(tester);
    expect(find.text('Sensor de nivel'), findsWidgets);
  });

  testWidgets('se puede crear un canal nuevo y queda en el historial', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text(_andres));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Registrar acción'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Agregar canal'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Nombre del canal'),
      'WhatsApp',
    );
    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();
    expect(find.text('WhatsApp'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Acción'),
      'Cotizar sensor',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    await _openHistoryTab(tester);
    expect(find.textContaining('WhatsApp'), findsWidgets);
  });

  testWidgets('registrar con "Cargar más" en curso refresca el historial', (
    tester,
  ) async {
    final repo = _SlowPageRepo();
    await _pump(tester, repository: repo);
    await tester.tap(find.text(_andres));
    await tester.pumpAndSettle();
    await _openHistoryTab(tester);
    await tester.tap(find.text('Cargar más'));
    await tester.pump();

    await tester.tap(find.text('Detalle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Registrar acción'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Acción'),
      'Nuevo',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    repo.slowPage.complete((
      items: [_entry('Antiguo')],
      hasMore: false,
    ));
    await tester.pumpAndSettle();

    expect(repo.firstPageCalls, 2);
    await _openHistoryTab(tester);
    expect(find.text('Contacto 2'), findsOneWidget);
    expect(find.text('Antiguo'), findsNothing);
  });

  testWidgets('la lista no ofrece contacto en un archivado', (tester) async {
    await _pump(tester, repository: _LeadsRepo('ARCHIVED'));
    await tester.tap(find.text('Lista'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Filtros'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Incluir cerrados'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();

    expect(find.text('Ana'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Acción'), findsNothing);
    expect(find.text('Perdido'), findsNothing);
    await tester.tap(find.text('Ana'));
    await tester.pumpAndSettle();
    // La barra del ciclo nombra el paso; lo que no debe haber es el botón.
    expect(find.byIcon(Icons.add_comment_outlined), findsNothing);
    expect(find.byKey(const ValueKey('sales-next-step')), findsNothing);
  });

  testWidgets('en 390 se mueve con el menú, sin arrastrar', (tester) async {
    await _pump(tester, size: const Size(390, 844));

    expect(find.byType(Draggable<LeadItem>), findsNothing);
    await tester.tap(find.byTooltip('Acciones del prospecto').first);
    await tester.pumpAndSettle();
    expect(find.text('Registrar con acción'), findsOneWidget);
    expect(find.text('Crear oportunidad'), findsOneWidget);
    expect(find.text('Marcar como perdido'), findsOneWidget);
  });

  testWidgets('a 1366 el tablero no se desborda', (tester) async {
    await _pump(tester, size: const Size(1366, 768));
    expect(tester.takeException(), isNull);
  });

  testWidgets('el detalle muestra todos los contactos', (tester) async {
    await _pump(tester, size: const Size(390, 844));
    await tester.scrollUntilVisible(
      find.text('Roberto Henríquez'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Roberto Henríquez'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(Tab, 'Historial'), findsOneWidget);
    await _openHistoryTab(tester);
    expect(find.text('Estaba evaluando presupuesto.'), findsOneWidget);
    expect(
      find.text(
        '${NereusFormat.dateTime(DateTime(2026, 11, 20, 10, 30))} · Reunión',
      ),
      findsOneWidget,
    );
  });

  testWidgets('el historial muestra error, reintenta y queda vacío', (
    tester,
  ) async {
    final repo = _FlakyRepo();
    await _pump(tester, repository: repo);
    await tester.tap(find.text(_andres));
    await tester.pumpAndSettle();
    await _openHistoryTab(tester);

    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(repo.calls, 2);
    expect(
      find.text('Todavía no hay contactos registrados.'),
      findsOneWidget,
    );
  });
}

class _FailOnceRepo extends FixtureCrmRepository {
  final error = DioException.connectionError(
    requestOptions: RequestOptions(),
    reason: 'sin red',
  );
  var _failed = false;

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
    if (!_failed) {
      _failed = true;
      throw error;
    }
    return super.registerContact(
      leadId: leadId,
      channel: channel,
      outcome: outcome,
      requirementText: requirementText,
    );
  }
}

LeadRequirementItem _entry(String text) => LeadRequirementItem(
  id: text,
  outcome: 'with_requirement',
  text: text,
);

class _SlowPageRepo extends FixtureCrmRepository {
  final slowPage = Completer<LeadRequirementPage>();
  int firstPageCalls = 0;

  @override
  Future<LeadRequirementPage> leadRequirements(
    String id, {
    int page = 1,
  }) {
    if (page > 1) return slowPage.future;
    firstPageCalls++;
    return Future.value((
      items: [_entry('Contacto $firstPageCalls')],
      hasMore: true,
    ));
  }
}

class _LeadsRepo extends FixtureCrmRepository {
  _LeadsRepo(this.status, {this.deal = false});

  final String status;
  final bool deal;

  @override
  Future<List<LeadItem>> leads({
    String? createdFrom,
    String? createdTo,
    String? status,
    String? search,
    String? sourceId,
    bool agenda = false,
  }) async => [
    LeadItem(
      id: 'l1',
      firstName: 'Ana',
      status: this.status,
      requirementOutcome: 'with_requirement',
      hasOpportunity: deal,
    ),
  ];
}

class _FlakyRepo extends FixtureCrmRepository {
  int calls = 0;

  @override
  Future<LeadRequirementPage> leadRequirements(
    String id, {
    int page = 1,
  }) async {
    if (++calls == 1) {
      throw DioException.connectionError(
        requestOptions: RequestOptions(),
        reason: 'sin red',
      );
    }
    return (items: <LeadRequirementItem>[], hasMore: false);
  }
}

/// Los contactos viven en la pestaña Historial de la ficha.
Future<void> _openHistoryTab(WidgetTester tester) async {
  await tester.tap(find.text('Historial'));
  await tester.pumpAndSettle();
}
