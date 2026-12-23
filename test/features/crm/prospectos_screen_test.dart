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
import 'package:nereus_app/features/crm/presentation/lead_form.dart';
import 'package:nereus_app/features/crm/presentation/prospectos_screen.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/crm_refresh.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';

Finder _inDialog(String text) => find.descendant(
  of: find.byType(AlertDialog),
  matching: find.text(text),
);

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

  testWidgets('la Agenda muestra a todos y filtra por tipo con su conteo', (
    tester,
  ) async {
    await tester.pumpWidget(_agendaApp(_GoogleRepo(), _agendaLeads));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agenda'));
    await tester.pumpAndSettle();

    // Todos los contactos, no solo los prospectos.
    expect(find.text('Agro Sur'), findsWidgets);
    expect(find.text('Riego Ltda'), findsOneWidget);
    expect(find.text('Contacto'), findsWidgets);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Proveedor'));
    await tester.pumpAndSettle();
    expect(find.text('Riego Ltda'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Contacto'));
    await tester.pumpAndSettle();
    expect(find.text('Comercial Norte'), findsWidgets);
    expect(find.text('Agro Sur'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Todos'));
    await tester.pumpAndSettle();
    expect(find.text('Agro Sur'), findsWidgets);
  });

  testWidgets('un contacto de la agenda pasa a prospecto de a uno o varios', (
    tester,
  ) async {
    final repo = _GoogleRepo();
    await tester.pumpWidget(_agendaApp(repo, _agendaLeads));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agenda'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Contacto'));
    await tester.pumpAndSettle();

    // Solo los que aún no son prospectos ofrecen «Hacer prospecto».
    await tester.tap(find.text('Hacer prospecto'));
    await tester.pumpAndSettle();
    expect(repo.relations.single.$1, ['c1']);
    expect(repo.relations.single.$2, 'PROSPECT');

    await tester.tap(find.widgetWithText(ChoiceChip, 'Todos'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(find.text('1 seleccionado'), findsOneWidget);
    await tester.tap(find.text('Convertir en prospecto'));
    await tester.pumpAndSettle();
    expect(repo.relations.length, 2);
    expect(find.text('1 seleccionado'), findsNothing);
  });

  testWidgets('trae contactos de Google a la agenda sin hacerlos prospectos', (
    tester,
  ) async {
    final repo = _GoogleRepo();
    await tester.pumpWidget(_agendaApp(repo, _agendaLeads));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agenda'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Importar de Google'));
    await tester.pumpAndSettle();

    expect(find.text('Luis Soto'), findsOneWidget);
    // Los que ya están en la agenda no estorban entre los nuevos.
    expect(find.textContaining('Ya está en la agenda'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Ya en la agenda'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ya está en la agenda'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Nuevos'));
    await tester.pumpAndSettle();

    // Nada viene marcado; el check de prospecto aparece recién al elegir.
    expect(_inDialog('Prospecto'), findsNothing);
    expect(find.text('Referido por (opcional)'), findsNothing);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Agregar a la agenda'),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Luis Soto'));
    await tester.pumpAndSettle();
    expect(_inDialog('Prospecto'), findsOneWidget);
    await tester.tap(find.text('Agregar 1 contacto'));
    await tester.pumpAndSettle();

    final sent = repo.imported.single;
    expect(sent.contact.resourceName, 'people/c1');
    expect(sent.isProspect, isFalse);
    expect(find.text('Se agregó 1 contacto a la agenda.'), findsOneWidget);
  });

  testWidgets('el check de prospecto lo guarda como prospecto', (tester) async {
    final repo = _GoogleRepo();
    await tester.pumpWidget(_agendaApp(repo, _agendaLeads));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agenda'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Importar de Google'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Luis Soto'));
    await tester.pumpAndSettle();
    await tester.tap(_inDialog('Prospecto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agregar 1 contacto'));
    await tester.pumpAndSettle();
    expect(repo.imported.single.isProspect, isTrue);
  });

  testWidgets('un contacto con la etiqueta de Kilde entra como prospecto', (
    tester,
  ) async {
    final repo = _LabelledGoogleRepo();
    await tester.pumpWidget(_agendaApp(repo, _agendaLeads));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agenda'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Importar de Google'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Con etiqueta Kilde'));
    await tester.pumpAndSettle();
    expect(find.text('Luis Soto'), findsOneWidget);
    await tester.tap(find.text('Luis Soto'));
    await tester.pumpAndSettle();
    expect(
      find.text('Entra como prospecto: ya tiene la etiqueta en Google.'),
      findsOneWidget,
    );
    expect(_inDialog('Contacto'), findsNothing);
    await tester.tap(find.text('Agregar 1 contacto'));
    await tester.pumpAndSettle();
    expect(repo.imported.single.isProspect, isTrue);
  });

  testWidgets('permite elegir varios contactos o solo algunos', (tester) async {
    tester.view.physicalSize = const Size(1400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _ManyGoogleRepo();
    await tester.pumpWidget(_agendaApp(repo, _agendaLeads));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agenda'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Importar de Google'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Seleccionar todos (3)'));
    await tester.pumpAndSettle();
    expect(find.text('Agregar 3 contactos'), findsOneWidget);

    // Se desmarca Marta y quedan los otros dos.
    await tester.tap(_inDialog('Marta'));
    await tester.pumpAndSettle();
    expect(find.text('Agregar 2 contactos'), findsOneWidget);

    // «Todos como prospecto» aplica a los elegidos.
    await tester.tap(_inDialog('Sí'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agregar 2 contactos'));
    await tester.pumpAndSettle();
    expect(repo.imported.map((c) => c.contact.resourceName), [
      'people/c1',
      'people/c3',
    ]);
    expect(repo.imported.every((c) => c.isProspect), isTrue);
  });

  testWidgets('crea un contacto local desde la agenda', (tester) async {
    tester.view.physicalSize = const Size(1400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _GoogleRepo();
    await tester.pumpWidget(_agendaApp(repo, _agendaLeads));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agenda'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nuevo contacto'));
    await tester.pumpAndSettle();

    // Nace como «Contacto»: no entra al embudo.
    expect(find.text('Tipo de relación'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Nombre'), 'Ana');
    final create = find.widgetWithText(FilledButton, 'Crear');
    await tester.scrollUntilVisible(
      create,
      300,
      scrollable: find
          .descendant(
            of: find.byType(LeadForm),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    tester.widget<FilledButton>(create).onPressed!();
    await tester.pumpAndSettle();
    expect(repo.created.single.relationType, contactRelation);
  });

  testWidgets('guarda un contacto de la agenda en Google', (tester) async {
    final repo = _GoogleRepo();
    await tester.pumpWidget(_agendaApp(repo, _agendaLeads));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agenda'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Guardar en Google Contactos').first);
    await tester.pumpAndSettle();
    expect(repo.pushed, hasLength(1));
    expect(find.textContaining('quedó en tu Google Contactos'), findsOneWidget);
  });

  testWidgets('descarta y restaura contactos y sincroniza con Google', (
    tester,
  ) async {
    final repo = _GoogleRepo();
    await tester.pumpWidget(_agendaApp(repo, _agendaLeads));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agenda'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Importar de Google'));
    await tester.pumpAndSettle();

    expect(find.text('Luis Soto'), findsOneWidget);
    expect(find.textContaining('Última sincronización'), findsOneWidget);

    await tester.tap(find.byTooltip('No es un contacto para la agenda'));
    await tester.pumpAndSettle();
    expect(repo.dismissed, ['people/c1']);
    expect(find.text('Luis Soto'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Descartados'));
    await tester.pumpAndSettle();
    expect(find.text('Luis Soto'), findsOneWidget);
    await tester.tap(find.text('Restaurar'));
    await tester.pumpAndSettle();
    expect(repo.restored, ['people/c1']);
    expect(find.text('Luis Soto'), findsNothing);

    await tester.tap(find.text('Sincronizar ahora'));
    await tester.pumpAndSettle();
    expect(repo.syncs, 1);
    expect(
      find.text(
        '2 actualizado(s) desde Google · 1 enviado(s) a Google · '
        '1 pasó(aron) a prospecto por la etiqueta de Google.',
      ),
      findsOneWidget,
    );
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
  final dismissed = <String>[];
  final restored = <String>[];
  int syncs = 0;
  final relations = <(List<String>, String)>[];
  final created = <LeadLinks>[];
  final pushed = <String>[];

  @override
  Future<void> pushLeadToGoogle(String leadId) async => pushed.add(leadId);

  @override
  Future<LeadItem> createLead({
    String? jobTitleId,
    required String firstName,
    String? lastName,
    String? email,
    String? phone,
    String? company,
    String? notes,
    String? sourceId,
    int score = 0,
    LeadLinks? links,
    String? region,
    String? commune,
  }) async {
    created.add(links ?? const LeadLinks());
    return LeadItem(
      id: 'new',
      createdAt: DateTime(2026),
      firstName: firstName,
      score: 0,
    );
  }

  @override
  Future<GoogleContactsPage> googleContacts({
    String query = '',
    String pageToken = '',
  }) async => GoogleContactsPage(
    lastSyncedAt: DateTime(2026, 12, 22, 19, 30),
    items: [
      GoogleContact(
        resourceName: 'people/c1',
        firstName: 'Luis',
        lastName: 'Soto',
        email: 'luis@agro.cl',
        company: 'Agro Sur',
        dismissed:
            dismissed.contains('people/c1') && !restored.contains('people/c1'),
      ),
      const GoogleContact(
        resourceName: 'people/c2',
        firstName: 'Marta',
        email: 'marta@agro.cl',
        leadId: 'l9',
      ),
    ],
  );

  @override
  Future<void> dismissGoogleContacts(List<String> resourceNames) async =>
      dismissed.addAll(resourceNames);

  @override
  Future<void> restoreGoogleContacts(List<String> resourceNames) async =>
      restored.addAll(resourceNames);

  @override
  Future<int> setRelation(List<String> leadIds, String relationType) async {
    relations.add((leadIds, relationType));
    return leadIds.length;
  }

  @override
  Future<GoogleSyncResult> syncGoogleContacts() async {
    syncs++;
    return GoogleSyncResult(
      fromGoogle: 2,
      toGoogle: 1,
      prospectsFromGoogle: 1,
      lastSyncedAt: DateTime(2026, 12, 22, 20, 0),
    );
  }

  @override
  Future<GoogleImportResult> importGoogleContacts(
    List<GoogleContactChoice> choices,
  ) async {
    imported.addAll(choices);
    return GoogleImportResult(created: choices.length);
  }
}

class _ManyGoogleRepo extends _GoogleRepo {
  @override
  Future<GoogleContactsPage> googleContacts({
    String query = '',
    String pageToken = '',
  }) async => const GoogleContactsPage(
    items: [
      GoogleContact(resourceName: 'people/c1', firstName: 'Luis'),
      GoogleContact(resourceName: 'people/c2', firstName: 'Marta'),
      GoogleContact(resourceName: 'people/c3', firstName: 'Nora'),
    ],
  );
}

const _agendaLeads = [
  LeadItem(
    id: 'l1',
    firstName: 'Ana',
    company: 'Agro Sur',
    links: LeadLinks(relationType: 'SUPPLIER'),
  ),
  LeadItem(id: 'l2', firstName: 'Beto', company: 'Riego Ltda'),
  LeadItem(
    id: 'c1',
    firstName: 'Carla',
    company: 'Comercial Norte',
    links: LeadLinks(relationType: 'CONTACT'),
  ),
];

Widget _agendaApp(CrmRepository repo, List<LeadItem> leads) => ProviderScope(
  overrides: [
    sessionProvider.overrideWith(_AdminSession.new),
    crmRepositoryProvider.overrideWithValue(repo),
    leadsProvider.overrideWith(
      (ref, range) async => [
        for (final l in leads)
          if (l.links.relationType == 'PROSPECT') l,
      ],
    ),
    agendaContactsProvider.overrideWith((ref) async => leads),
  ],
  child: MaterialApp(
    theme: AppTheme.light(),
    home: const ProspectosScreen(),
  ),
);

class _LabelledGoogleRepo extends _GoogleRepo {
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
        inKilde: true,
      ),
    ],
  );
}
