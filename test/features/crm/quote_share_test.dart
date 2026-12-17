import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/auth/domain/session_models.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/catalog/providers/journey_providers.dart';
import 'package:nereus_app/features/crm/data/fixture_crm_repository.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/quote_share.dart';
import 'package:nereus_app/features/crm/presentation/cotizacion_public_screen.dart';
import 'package:nereus_app/features/crm/presentation/kilde_quotes_screen.dart';
import 'package:nereus_app/features/customers/domain/client_models.dart';

void main() {
  test('el enlace público de la demo lleva demo=1', () {
    expect(
      quoteSharePath('q-1042', demo: true),
      '/cotizacion/q-1042?demo=1',
    );
    expect(quoteSharePath('q-1042'), '/cotizacion/q-1042');
  });

  test('la cotización lee cliente e ítems', () {
    final quote = KildeQuote.fromJson(const {
      'id': 'q',
      'order_number': 'COT-9',
      'kilde_quote_status': 'sent',
      'client': {'name': 'APR Valle del Itata'},
      'products': [
        {'product_name': 'Datalogger', 'quantity': 2, 'unit_price': '1000'},
      ],
    });
    expect(quote.clientName, 'APR Valle del Itata');
    expect(quote.lines.single.name, 'Datalogger');
    expect(quote.total, 2000);
    final discounted = KildeQuote.fromJson(const {
      'id': 'q2',
      'order_number': 'COT-10',
      'total_amount': '3000000.00',
      'products': [
        {
          'product_name': 'Equipo',
          'quantity': 2,
          'unit_price': '1500000.00',
          'discount_percentage': '10.00',
          'final_price': '2700000.00',
        },
      ],
    });
    expect(discounted.lines.single.total, 2700000);
    expect(discounted.total, 2700000);
    expect(
      const QuoteDraft(
        clientId: '1',
        clientName: 'Fundo',
        glosa: 'Equipo',
        quantity: 2,
        unitPrice: 1500000,
        discount: 10,
      ).total,
      2700000,
    );
    expect(quoteDocument(quote), contains('Datalogger'));
  });

  test('la demo crea una cotización y el cliente la aprueba', () async {
    final repo = FixtureCrmRepository();
    final created = await repo.createQuotation(
      const QuoteDraft(
        clientId: '1',
        clientName: 'Agrícola Santa Rosa SpA',
        glosa: 'Caseta de pozo',
        quantity: 1,
        unitPrice: 1500000,
      ),
    );
    expect(created.clientName, 'Agrícola Santa Rosa SpA');
    expect(created.lines.single.name, 'Caseta de pozo');
    expect((await repo.quotations()).first.id, created.id);
    await repo.quoteAction(created.id, 'accept');
    expect((await repo.quotation(created.id)).status, 'accepted');
    expect(
      quoteDocument(await repo.quotation('q-1042')),
      contains('APR Valle'),
    );
  });

  testWidgets(
    'cotizaciones muestra solo subir PDF y el enlace para compartir',
    (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dataModeProvider.overrideWithValue(NereusDataMode.fixture),
            sessionProvider.overrideWith(_AdminSession.new),
            customerClientsProvider.overrideWith(
              (ref) async => const [
                ClientItem(id: '1', name: 'Agrícola Santa Rosa SpA'),
              ],
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: const KildeQuotesScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Nueva cotización'), findsNothing);
      expect(find.text('Subir cotización (PDF)'), findsOneWidget);
      expect(find.byTooltip('Más acciones'), findsWidgets);
      await tester.tap(find.byTooltip('Más acciones').first);
      await tester.pumpAndSettle();
      expect(find.text('Copiar enlace'), findsOneWidget);
      expect(find.text('Vista pública'), findsOneWidget);
      expect(find.text('Descargar resumen'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      // El enlace ya no se muestra crudo: se copia desde el menú.
      expect(find.textContaining('/cotizacion/q-1042?demo=1'), findsNothing);
    },
  );

  testWidgets('la vista pública descarga y aprueba la cotización', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dataModeProvider.overrideWithValue(NereusDataMode.fixture),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const CotizacionPublicScreen(id: 'q-1042'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('APR Valle del Itata'), findsOneWidget);
    expect(find.textContaining('Datalogger de pozo'), findsOneWidget);
    expect(find.text('Descargar'), findsOneWidget);
    expect(find.text('Aprobar'), findsOneWidget);

    await tester.tap(find.text('Descargar'));
    await tester.pumpAndSettle();
    expect(find.text('Resumen descargado.'), findsOneWidget);

    final approve = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Aprobar'),
    );
    expect(approve.onPressed, isNotNull);
    await tester.tap(find.widgetWithText(FilledButton, 'Aprobar'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('ya fue aprobada'),
      findsOneWidget,
    );
  });

  testWidgets('la vista pública muestra una cotización real en borrador', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(3828, 1924);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final quote = KildeQuote.fromJson(const {
      'id': '9015145d',
      'order_number': 'B2-261215-0005',
      'status': 'DRAFT',
      'kilde_quote_status': 'rejected',
      'rejection_reason': 'Presupuesto 2027 aún no aprobado',
      'client_po_number': '',
      'external_number': '',
      'discount_approval_status': '',
      'client': {'id': 16, 'name': 'Agrícola Valle del Itata SpA'},
      'total_amount': 2100000.0,
      'net_amount': 1764705.88,
      'tax_amount': 335294.12,
      'tax_rate': 19.0,
      'observation': 'Ampliación de sensores',
      'opportunity': '183f0ba2',
      'valid_until': '2026-12-30',
      'products': [
        {
          'product_name': 'Nereus MQTT',
          'quantity': 1,
          'unit_price': 2100000,
          'final_price': 2100000,
        },
      ],
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          publicQuoteProvider('9015145d').overrideWith((ref) async => quote),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const CotizacionPublicScreen(id: '9015145d'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Nereus MQTT'), findsOneWidget);
    expect(find.text('Agrícola Valle del Itata SpA'), findsOneWidget);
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
