import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/domain/quote_actions.dart';
import 'package:nereus_app/features/crm/presentation/quote_seller_card.dart';

KildeQuote _quote(
  String status, {
  String discount = '',
  bool received = false,
  bool immutable = false,
  String? po,
  String? validUntil = '2099-12-31',
}) => KildeQuote(
  id: 'q-$status',
  number: 'COT-$status',
  status: status,
  discountStatus: discount,
  receptionConfirmed: received,
  immutable: immutable,
  poNumber: po,
  validUntil: validUntil,
  total: 1000000,
);

QuoteActionPlan _plan(
  KildeQuote quote, {
  String? role = kildeSalesRep,
  bool blocking = false,
  bool canEdit = true,
}) => planQuoteActions(
  quote,
  roleCode: role,
  blockingRfiOpen: blocking,
  canEdit: canEdit,
  today: DateTime(2026, 12, 15),
);

void main() {
  group('plan por estado', () {
    test('borrador: Enviar es la principal', () {
      final plan = _plan(_quote('draft'));
      expect(plan.primary!.action, QuoteAction.send);
      expect(plan.primary!.enabled, isTrue);
      expect(plan.all, [QuoteAction.send, QuoteAction.edit]);
    });

    test('borrador con descuento pendiente: Enviar apagado con el motivo', () {
      final plan = _plan(_quote('draft', discount: 'pending'));
      expect(plan.primary!.action, QuoteAction.send);
      expect(plan.primary!.enabled, isFalse);
      expect(plan.primary!.reason, pendingDiscountLabel);
    });

    test('el Líder decide el descuento pendiente primero', () {
      final plan = _plan(
        _quote('draft', discount: 'pending'),
        role: kildeSalesLead,
      );
      expect(plan.primary!.action, QuoteAction.approveDiscount);
      expect(plan.all, contains(QuoteAction.rejectDiscount));
      expect(
        plan.more.firstWhere((i) => i.action == QuoteAction.send).enabled,
        isFalse,
      );
    });

    test('consulta bloqueante abierta apaga Enviar', () {
      final plan = _plan(_quote('draft'), blocking: true);
      expect(plan.primary!.enabled, isFalse);
      expect(plan.primary!.reason, contains('bloqueante'));
    });

    test('enviada sin recepción: Confirmar recepción y el resto en Más', () {
      final plan = _plan(_quote('sent'));
      expect(plan.primary!.action, QuoteAction.confirmReception);
      expect(plan.more.map((i) => i.action), [
        QuoteAction.accept,
        QuoteAction.object,
        QuoteAction.reject,
        QuoteAction.newVersion,
      ]);
    });

    test('enviada con recepción confirmada: Aceptar es la principal', () {
      final plan = _plan(_quote('sent', received: true));
      expect(plan.primary!.action, QuoteAction.accept);
      expect(plan.all, isNot(contains(QuoteAction.confirmReception)));
    });

    test('enviada vencida: solo Nueva versión, no se puede aceptar', () {
      final plan = _plan(_quote('sent', validUntil: '2026-12-01'));
      expect(plan.all, [QuoteAction.newVersion]);
      expect(plan.primary!.enabled, isTrue);
    });

    test('objetada: Editar y reenviar, sin aceptar ni rechazar', () {
      final plan = _plan(_quote('objected'));
      expect(plan.primary!.action, QuoteAction.edit);
      expect(plan.all, [QuoteAction.edit, QuoteAction.send]);
    });

    test('rechazada: sin acciones de transición', () {
      final plan = _plan(_quote('rejected'));
      expect(plan.primary, isNull);
      expect(plan.more, isEmpty);
    });

    test('aceptada sin OC: Registrar OC; con OC no queda nada', () {
      final open = _plan(_quote('accepted', immutable: true));
      expect(open.primary!.action, QuoteAction.registerPo);
      final done = _plan(_quote('accepted', immutable: true, po: 'OC-1'));
      expect(done.primary, isNull);
    });

    test('versión anterior inmutable solo se consulta', () {
      final plan = _plan(_quote('sent', immutable: true));
      expect(plan.all, isEmpty);
    });

    test('sin diálogo de edición no se ofrece editar ni versionar', () {
      expect(
        _plan(_quote('sent'), canEdit: false).all,
        isNot(contains(QuoteAction.newVersion)),
      );
      expect(
        _plan(_quote('draft'), canEdit: false).all,
        isNot(contains(QuoteAction.edit)),
      );
    });
  });

  group('tarjeta', () {
    Future<void> pumpCard(
      WidgetTester tester,
      KildeQuote quote, {
      bool blocking = false,
    }) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (_, _) => Scaffold(
                  body: SingleChildScrollView(
                    child: QuoteSellerCard(
                      quote: quote,
                      demo: true,
                      roleCode: kildeSalesRep,
                      blocking: blocking,
                      onAction: (_) {},
                      onText: (_, _, _) {},
                      onPo: () {},
                      onDownload: () {},
                      onVersions: () {},
                      onNewVersion: quote.immutable ? null : () {},
                      onRfi: () {},
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final casos = <String, (KildeQuote, String?)>{
      'borrador': (_quote('draft'), 'Enviar'),
      'enviada': (_quote('sent'), 'Confirmar recepción'),
      'enviada recibida': (_quote('sent', received: true), 'Aceptar'),
      'objetada': (_quote('objected'), 'Editar'),
      'rechazada': (_quote('rejected'), null),
      'aceptada': (_quote('accepted', immutable: true), 'Registrar OC'),
    };
    for (final entry in casos.entries) {
      testWidgets('${entry.key}: una acción principal y menú Más', (
        tester,
      ) async {
        await pumpCard(tester, entry.value.$1);
        expect(tester.takeException(), isNull);
        final label = entry.value.$2;
        // Solo hay un botón relleno como máximo: la acción principal.
        expect(
          find.byType(FilledButton),
          label == null ? findsNothing : findsOneWidget,
        );
        if (label != null) {
          expect(find.widgetWithText(FilledButton, label), findsOneWidget);
        }
        // Ya no hay una hilera de botones del mismo peso.
        expect(find.byType(OutlinedButton), findsNothing);
        expect(find.byTooltip('Más acciones'), findsOneWidget);
      });
    }

    testWidgets('el menú de una rechazada no ofrece Aceptar ni Enviar', (
      tester,
    ) async {
      await pumpCard(tester, _quote('rejected'));
      await tester.tap(find.byTooltip('Más acciones'));
      await tester.pumpAndSettle();
      expect(find.text('Aceptar'), findsNothing);
      expect(find.text('Enviar'), findsNothing);
      expect(find.text('Objetar'), findsNothing);
      expect(find.text('Versiones'), findsOneWidget);
      expect(find.text('Copiar enlace'), findsOneWidget);
    });

    testWidgets('el menú de una enviada agrupa Objetar y Rechazar', (
      tester,
    ) async {
      await pumpCard(tester, _quote('sent', received: true));
      await tester.tap(find.byTooltip('Más acciones'));
      await tester.pumpAndSettle();
      expect(find.text('Objetar'), findsOneWidget);
      expect(find.text('Rechazar'), findsOneWidget);
      expect(find.text('Nueva versión'), findsOneWidget);
    });
  });
}
