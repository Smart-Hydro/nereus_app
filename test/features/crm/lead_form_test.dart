import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/crm/data/crm_repository.dart';
import 'package:nereus_app/features/crm/data/lead_company_repository.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_links.dart';
import 'package:nereus_app/features/crm/presentation/lead_form.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/lead_company_providers.dart';

void main() {
  test('el detalle del API llena empresa, planta y origen', () {
    final lead = LeadItem.fromJson(const {
      'id': 'l1',
      'first_name': 'Ana',
      'client': 7,
      'client_name': 'Agrícola Norte',
      'plant': 'p1',
      'plant_name': 'Planta 1',
      'origin_type': 'REFERRAL',
      'referred_by_client': null,
      'referred_by_name': 'Luis',
    });

    expect(lead.originLabel, 'Referido');
    expect(lead.links.toBody(), {
      'client': '7',
      'plant': 'p1',
      'origin_type': 'REFERRAL',
      'referred_by_client': null,
      'referred_by_name': 'Luis',
      'relation_type': 'PROSPECT',
      'referred_by_relation': '',
    });
  });

  test('sin empresa no viaja planta, y sin referido no viaja referidor', () {
    const links = LeadLinks(
      plantId: 'p1',
      originType: 'FAIR',
      referredById: '3',
      referredByName: 'Luis',
    );

    expect(links.toBody(), {
      'client': null,
      'plant': null,
      'origin_type': 'FAIR',
      'referred_by_client': null,
      'referred_by_name': '',
      'relation_type': 'PROSPECT',
      'referred_by_relation': '',
    });
  });

  testWidgets('vincular una empresa existente no crea otra y al cambiarla '
      'se limpia la planta', (tester) async {
    final companies = _Companies();
    final crm = _Crm();
    await _pump(tester, crm, companies);
    await tester.enterText(find.widgetWithText(TextField, 'Nombre'), 'Ana');

    await _pickCompany(tester, 'Agrícola Norte');
    await tester.tap(find.text('Sin planta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pozo Norte').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Quitar'));
    await tester.pumpAndSettle();
    expect(find.text('Planta'), findsNothing);
    await _pickCompany(tester, 'Viña Sur');
    await tester.tap(find.text('Sin planta'));
    await tester.pumpAndSettle();
    expect(find.text('Pozo Norte'), findsNothing);
    await tester.tap(find.text('Sin planta').last);
    await tester.pumpAndSettle();

    await _submit(tester);

    expect(companies.created, isEmpty);
    expect(crm.company, 'Viña Sur');
    expect(crm.links?.clientId, '2');
    expect(crm.links?.plantId, isNull);
  });

  testWidgets('crea la empresa como prospecto desde el buscador', (
    tester,
  ) async {
    final companies = _Companies();
    final crm = _Crm();
    await _pump(tester, crm, companies);

    await tester.tap(find.text('Empresa'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Buscar por nombre o RUT'),
      'Frutas Maule',
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crear «Frutas Maule»'));
    await tester.pumpAndSettle();

    expect(companies.created, ['Frutas Maule']);
    expect(find.text('Frutas Maule'), findsOneWidget);
  });

  testWidgets('crea la empresa con nombre y RUT en el bloque de creación', (
    tester,
  ) async {
    final companies = _Companies();
    final crm = _Crm();
    await _pump(tester, crm, companies);

    await tester.tap(find.text('Empresa'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Nombre de la empresa nueva *'),
      'Frutas Maule SpA',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'RUT de la empresa nueva (opcional)'),
      '76.123.456-7',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crear «Frutas Maule SpA»'));
    await tester.pumpAndSettle();

    expect(companies.created, ['Frutas Maule SpA']);
    expect(companies.createdDni, ['76.123.456-7']);
    expect(find.text('Frutas Maule SpA'), findsOneWidget);
  });

  testWidgets('el error 400 aparece junto al campo', (tester) async {
    final crm = _Crm()
      ..error = const ApiError(
        message: 'Introduzca un correo válido.',
        statusCode: 400,
        fields: {
          'email': ['Introduzca un correo válido.'],
        },
      );
    await _pump(tester, crm, _Companies());
    await tester.enterText(find.widgetWithText(TextField, 'Nombre'), 'Ana');
    await _submit(tester);

    final email = tester.widget<TextField>(
      find.widgetWithText(TextField, 'Correo'),
    );
    expect(email.decoration?.errorText, 'Introduzca un correo válido.');
  });
}

Future<void> _pickCompany(WidgetTester tester, String name) async {
  await tester.tap(find.text('Empresa'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile, name));
  await tester.pumpAndSettle();
}

Future<void> _submit(WidgetTester tester) async {
  await tester.ensureVisible(find.widgetWithText(FilledButton, 'Crear'));
  await tester.tap(find.widgetWithText(FilledButton, 'Crear'));
  await tester.pumpAndSettle();
}

Future<void> _pump(
  WidgetTester tester,
  _Crm crm,
  _Companies companies,
) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        crmRepositoryProvider.overrideWithValue(crm),
        leadCompanyRepositoryProvider.overrideWithValue(companies),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(body: LeadForm()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _Crm extends CrmRepository {
  _Crm() : super(dio: Dio());

  ApiError? error;
  String? company;
  LeadLinks? links;

  @override
  Future<LeadItem> createLead({
    required String firstName,
    String? lastName,
    String? email,
    String? phone,
    String? company,
    String? jobTitleId,
    String? notes,
    String? sourceId,
    int score = 0,
    LeadLinks? links,
    String? region,
    String? commune,
  }) async {
    final failure = error;
    if (failure != null) throw failure;
    this.company = company;
    this.links = links;
    return LeadItem(id: 'l1', firstName: firstName);
  }
}

class _Companies extends LeadCompanyRepository {
  _Companies() : super(dio: Dio());

  final created = <String>[];
  final createdDni = <String>[];

  @override
  Future<List<CompanyOption>> search(
    String query, {
    bool onlyClients = false,
  }) async {
    if (query.isNotEmpty) return const [];
    return const [
      CompanyOption(id: '1', name: 'Agrícola Norte'),
      CompanyOption(id: '2', name: 'Viña Sur'),
    ];
  }

  @override
  Future<CompanyOption> createProspect({
    required String name,
    String dni = '',
  }) async {
    created.add(name);
    createdDni.add(dni);
    return CompanyOption(id: '9', name: name, isProspect: true);
  }

  @override
  Future<List<PlantOption>> plants(String clientId) async => [
    if (clientId == '1') const PlantOption(id: 'p1', name: 'Pozo Norte'),
  ];
}
