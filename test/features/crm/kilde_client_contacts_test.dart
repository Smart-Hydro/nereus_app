import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/presentation/kilde_client_card.dart';

void main() {
  test('la línea del contacto muestra cargo y rol', () {
    expect(
      clientContactLine({
        'first_name': 'Ana',
        'last_name': 'Soto',
        'job_title_name': 'Jefa de riego',
        'contact_type': 'PRIMARY',
        'decision_maker': true,
        'email': 'ana@riego.cl',
      }),
      'Ana Soto · Jefa de riego · Contacto principal · Decide la compra · '
      'ana@riego.cl',
    );
    expect(
      clientContactLine({'first_name': 'Pedro', 'contact_type': 'SECONDARY'}),
      'Pedro · Contacto',
    );
  });

  Future<void> pump(WidgetTester tester, Map<String, dynamic> data) {
    return tester.pumpWidget(
      ProviderScope(
        overrides: [
          kildeClient360Provider('c1').overrideWith((ref) async => data),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: KildeClientCard(clientId: 'c1')),
          ),
        ),
      ),
    );
  }

  testWidgets('muestra personas de la empresa y la validación por OC', (
    tester,
  ) async {
    await pump(tester, {
      'client': {
        'id': 'c1',
        'name': 'Riego Norte',
        'commercial_status': 'CLIENT',
        'po_validated_at': '2026-12-01T12:00:00-03:00',
      },
      'contacts': [
        {
          'first_name': 'Ana',
          'last_name': 'Soto',
          'contact_type': 'PRIMARY',
          'job_title_name': 'Jefa de riego',
        },
      ],
    });
    await tester.pumpAndSettle();
    expect(find.text('Personas de la empresa'), findsOneWidget);
    expect(find.textContaining('Ana Soto · Jefa de riego'), findsOneWidget);
    expect(find.textContaining('Cliente validado por OC'), findsOneWidget);
  });

  testWidgets('cliente sin OC queda por validar', (tester) async {
    await pump(tester, {
      'client': {'id': 'c1', 'commercial_status': 'CLIENT'},
    });
    await tester.pumpAndSettle();
    expect(
      find.textContaining('falta subir la orden de compra'),
      findsOneWidget,
    );
    expect(find.text('Personas de la empresa'), findsNothing);
  });
}
