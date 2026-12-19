import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/presentation/lead_business_card.dart';

void main() {
  Future<void> pump(WidgetTester tester, LeadItem lead, {String? planta}) {
    return tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: LeadBusinessCard(
              lead: lead,
              columnTone: Colors.teal,
              planta: planta,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('muestra quién es, dónde está y cómo contactarlo', (
    tester,
  ) async {
    await pump(
      tester,
      const LeadItem(
        id: 'l1',
        firstName: 'Andrés',
        lastName: 'Vidal',
        company: 'Agroindustrial El Sauce',
        jobTitleName: 'Jefe de operaciones',
        phone: '980000005',
        email: 'andres@ejemplo.cl',
        region: 'IX',
        commune: 'Temuco',
      ),
      planta: 'Planta Norte',
    );
    expect(find.text('Andrés Vidal'), findsOneWidget);
    expect(find.text('AV'), findsOneWidget);
    expect(
      find.text('Jefe de operaciones · Agroindustrial El Sauce'),
      findsOneWidget,
    );
    expect(
      find.text('Planta Planta Norte · Temuco, La Araucanía'),
      findsOneWidget,
    );
    expect(find.text('980000005'), findsOneWidget);
    expect(find.text('andres@ejemplo.cl'), findsOneWidget);
    expect(find.byTooltip('Llamar'), findsOneWidget);
    expect(find.byTooltip('Escribir'), findsOneWidget);
    expect(find.byTooltip('Copiar'), findsNWidgets(2));
  });

  testWidgets('sin teléfono ni correo no salen los botones de contacto', (
    tester,
  ) async {
    await pump(tester, const LeadItem(id: 'l2', firstName: 'Ana'));
    expect(find.text('Ana'), findsOneWidget);
    expect(find.byTooltip('Llamar'), findsNothing);
    expect(find.byTooltip('Escribir'), findsNothing);
    expect(find.byTooltip('Copiar'), findsNothing);
  });
}
