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
import 'package:nereus_app/features/crm/domain/google_contact.dart';
import 'package:nereus_app/features/crm/domain/lead_links.dart';
import 'package:nereus_app/features/crm/domain/sales_routes.dart';
import 'package:nereus_app/features/google/google_calendar.dart';
import 'package:nereus_app/features/google/google_repository.dart';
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
    await tester.ensureVisible(find.text('Yo'));
    await tester.tap(find.text('Yo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Martín Soto').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(repo.requirementText, 'Telemetría en 3 pozos');
    expect(repo.assigneeId, '7');
  });

  testWidgets('al elegir Reunión se agenda sola al guardar la acción', (
    tester,
  ) async {
    final repo = _RegisterRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_AdminSession.new),
          crmRepositoryProvider.overrideWithValue(repo),
          googleStatusProvider.overrideWith(
            (ref) async =>
                const GoogleStatus(configured: true, connected: true),
          ),
          kildeTeamProvider.overrideWith((ref) async => const []),
          leadsProvider.overrideWith(
            (ref, range) async => const [
              LeadItem(
                id: 'l1',
                firstName: 'Ana',
                email: 'ana@ejemplo.cl',
                company: 'Agro Sur',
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
    await tester.tap(find.byTooltip('Acciones del prospecto').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Registrar acción'));
    await tester.pumpAndSettle();

    expect(find.text('Guardar'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Reunión'));
    await tester.pumpAndSettle();
    expect(find.text('Agendar en Google Calendar con Meet'), findsOneWidget);
    expect(find.text('Guardar y agendar'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Acción'),
      'Presentar propuesta',
    );
    await tester.tap(find.text('Guardar y agendar'));
    await tester.pumpAndSettle();

    expect(repo.requirementText, 'Presentar propuesta');
    expect(repo.meetingTitle, 'Reunión · Ana · Agro Sur');
    expect(repo.meetingAttendees, ['ana@ejemplo.cl']);
    expect(repo.meetingStart?.hour, 10);
  });

  testWidgets('el calendario filtra por calendarios de Google y los muestra', (
    tester,
  ) async {
    final now = DateTime.now();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_AdminSession.new),
          leadsProvider.overrideWith((ref, range) async => const []),
          calendarEventsProvider.overrideWith((ref, q) async => const []),
          googleCalendarsProvider.overrideWith(
            (ref) async => const GoogleCalendarState(
              calendars: [
                GoogleCalendarInfo(
                  id: 'team',
                  name: 'Nereus · Prospectos',
                  colorHex: '#0b8043',
                ),
                GoogleCalendarInfo(id: 'me', name: 'Personal', primary: true),
              ],
              prospectCalendarId: 'team',
              visibleIds: ['team'],
            ),
          ),
          googleCalendarEventsProvider.overrideWith(
            (ref, q) async => [
              GoogleCalendarEvent(
                id: 'e1',
                calendarId: 'team',
                calendarName: 'Nereus · Prospectos',
                title: 'Demo con Riego Sur',
                start: DateTime(now.year, now.month, now.day, 11),
              ),
            ],
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const ProspectosScreen(vista: 'calendario'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('calendar-filter-app')), findsOneWidget);
    expect(find.text('Nereus · Prospectos · prospectos'), findsOneWidget);
    expect(find.text('Personal'), findsOneWidget);
    expect(
      find.text('Demo con Riego Sur', skipOffstage: false),
      findsOneWidget,
    );
    expect(find.text('Calendarios'), findsOneWidget);
  });

  testWidgets('la Agenda importa contactos de Google con su relación', (
    tester,
  ) async {
    final repo = _GoogleRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_AdminSession.new),
          crmRepositoryProvider.overrideWithValue(repo),
          leadsProvider.overrideWith(
            (ref, range) async => const [
              LeadItem(
                id: 'l1',
                firstName: 'Ana',
                company: 'Agro Sur',
                links: LeadLinks(relationType: 'SUPPLIER'),
              ),
              LeadItem(id: 'l2', firstName: 'Beto', company: 'Riego Ltda'),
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
    await tester.tap(find.text('Agenda'));
    await tester.pumpAndSettle();

    // Filtro por tipo de relación.
    expect(find.text('Agro Sur'), findsWidgets);
    expect(find.text('Riego Ltda'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Proveedor'));
    await tester.pumpAndSettle();
    expect(find.text('Riego Ltda'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Todos'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Importar de Google'));
    await tester.pumpAndSettle();
    expect(find.text('Luis Soto'), findsOneWidget);
    expect(find.textContaining('Ya es prospecto'), findsOneWidget);

    await tester.tap(find.text('Luis Soto'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Referido por (opcional)'),
      'Ferretería Norte',
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(DropdownButtonFormField<String>, 'Es un'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proveedor').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Importar 1'));
    await tester.pumpAndSettle();

    final sent = repo.imported.single;
    expect(sent.contact.resourceName, 'people/c1');
    expect(sent.relationType, 'SUPPLIER');
    expect(sent.referredByName, 'Ferretería Norte');
    expect(find.text('Se importó 1 contacto como prospecto.'), findsOneWidget);
  });
}

class _RegisterRepo extends CrmRepository {
  _RegisterRepo() : super(dio: Dio());

  String? meetingTitle;
  DateTime? meetingStart;
  List<String>? meetingAttendees;

  @override
  Future<MeetingResult> scheduleMeeting({
    String? leadId,
    String? opportunityId,
    required String title,
    required DateTime start,
    int minutes = 30,
    List<String> attendees = const [],
    bool withMeet = true,
    String description = '',
    String calendarId = '',
  }) async {
    meetingTitle = title;
    meetingStart = start;
    meetingAttendees = attendees;
    return const MeetingResult(meetUrl: 'https://meet.google.com/abc');
  }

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

class _GoogleRepo extends CrmRepository {
  _GoogleRepo() : super(dio: Dio());

  final imported = <GoogleContactChoice>[];

  @override
  Future<GoogleContactsPage> googleContacts({
    String query = '',
    String pageToken = '',
  }) async => const GoogleContactsPage(
    items: [
      GoogleContact(
        resourceName: 'people/c1',
        firstName: 'Luis',
        lastName: 'Soto',
        email: 'luis@agro.cl',
        company: 'Agro Sur',
      ),
      GoogleContact(
        resourceName: 'people/c2',
        firstName: 'Marta',
        email: 'marta@agro.cl',
        leadId: 'l9',
      ),
    ],
  );

  @override
  Future<GoogleImportResult> importGoogleContacts(
    List<GoogleContactChoice> choices,
  ) async {
    imported.addAll(choices);
    return GoogleImportResult(created: choices.length);
  }
}
