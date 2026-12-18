import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_performance.dart';
import 'package:nereus_app/features/crm/presentation/indicator_charts.dart';
import 'package:nereus_app/features/crm/presentation/indicator_group_panel.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

LeadItem _lead(String id, String name) => LeadItem.fromJson({
  'id': id,
  'first_name': name,
  'status': 'NEW',
  'priority': 'NORMAL',
});

void _size(WidgetTester tester, double width) {
  tester.view
    ..physicalSize = Size(width, 900)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _host({
  required List<LeadItem> leads,
  required ValueChanged<String> onOpen,
}) {
  return ProviderScope(
    overrides: [
      leadPerformanceProvider.overrideWith((ref, leadId) async {
        if (leadId == 'a') {
          return LeadPerformance.fromJson(const {
            'days_open': 12,
            'days_to_first_contact': 2,
            'contacts_count': 3,
          });
        }
        throw Exception('sin rendimiento');
      }),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () => showIndicatorGroupPanel(
                context,
                title: 'Origen: Web',
                leads: leads,
                onOpenLead: onOpen,
              ),
              child: const Text('Abrir panel'),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('muestra prospectos con rendimiento y abre la ficha', (
    tester,
  ) async {
    _size(tester, 1280);
    String? opened;
    await tester.pumpWidget(
      _host(
        leads: [_lead('a', 'Ana'), _lead('b', 'Beto')],
        onOpen: (id) => opened = id,
      ),
    );
    await tester.tap(find.text('Abrir panel'));
    await tester.pumpAndSettle();

    expect(find.text('Origen: Web'), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);
    expect(
      find.text('12 días abierto · 2 días al primer contacto · 3 contactos'),
      findsOneWidget,
    );
    // Sin rendimiento disponible se dice, en vez de inventar cifras.
    expect(find.text('Sin dato de rendimiento'), findsOneWidget);

    await tester.tap(find.text('Abrir ficha').first);
    await tester.pumpAndSettle();
    expect(opened, 'a');
    expect(find.text('Origen: Web'), findsNothing);
  });

  testWidgets('un grupo vacío lo dice', (tester) async {
    _size(tester, 1280);
    await tester.pumpWidget(_host(leads: const [], onOpen: (_) {}));
    await tester.tap(find.text('Abrir panel'));
    await tester.pumpAndSettle();
    expect(
      find.text('Sin prospectos en este grupo dentro del rango.'),
      findsOneWidget,
    );
  });

  testWidgets('en móvil se abre como hoja', (tester) async {
    _size(tester, 390);
    await tester.pumpWidget(
      _host(leads: [_lead('a', 'Ana')], onOpen: (_) {}),
    );
    await tester.tap(find.text('Abrir panel'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);
  });

  for (final entry in {
    1440.0: 3,
    1366.0: 3,
    1100.0: 3,
    700.0: 2,
    390.0: 1,
  }.entries) {
    testWidgets('rejilla de indicadores a ${entry.key.toInt()} px', (
      tester,
    ) async {
      _size(tester, entry.key);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: IndicatorGrid(
                children: [
                  for (var i = 0; i < 6; i++)
                    Container(
                      key: ValueKey('card$i'),
                      height: 180,
                      color: Colors.teal,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(IndicatorGrid.columnsFor(entry.key), entry.value);
      final first = tester.getTopLeft(find.byKey(const ValueKey('card0')));
      final last = tester.getTopLeft(find.byKey(const ValueKey('card5')));
      final sameRow = entry.value > 1;
      if (sameRow) {
        expect(last.dy, greaterThan(first.dy));
      } else {
        expect(last.dx, first.dx);
      }
    });
  }
}
