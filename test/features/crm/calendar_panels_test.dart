import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/crm/presentation/calendar_panels.dart';

Widget _long(String tag, {int rows = 60}) => Column(
  mainAxisSize: MainAxisSize.min,
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(tag),
    for (var i = 0; i < rows; i++) Text('$tag fila $i'),
  ],
);

Future<void> _pump(
  WidgetTester tester,
  double width, {
  int rows = 60,
}) async {
  tester.view
    ..physicalSize = Size(width, 800)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: SizedBox(
          height: 800,
          child: CalendarPanels(
            calendar: _long('CAL', rows: rows),
            agenda: _long('AGENDA', rows: rows),
            effort: _long('ESFUERZO', rows: rows),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final width in [1440.0, 1366.0, 1100.0]) {
    testWidgets(
      'escritorio ${width.toInt()} px: dos columnas con scroll propio',
      (tester) async {
        await _pump(tester, width);
        final cal = tester.getTopLeft(find.text('CAL'));
        final agenda = tester.getTopLeft(find.text('AGENDA'));
        final effort = tester.getTopLeft(find.text('ESFUERZO'));
        // Calendario a la izquierda; agenda y esfuerzo apilados a la derecha.
        expect(cal.dx, lessThan(agenda.dx));
        expect(agenda.dx, greaterThan(cal.dx));
        expect(effort.dx, greaterThan(cal.dx));
        expect(effort.dy, greaterThan(agenda.dy));
        // Cada cuadro desplaza su propio contenido.
        expect(
          find.ancestor(
            of: find.text('AGENDA fila 5'),
            matching: find.byType(SingleChildScrollView),
          ),
          findsOneWidget,
        );
        expect(
          find.ancestor(
            of: find.text('CAL fila 5'),
            matching: find.byType(SingleChildScrollView),
          ),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('calendar-panel')), findsOneWidget);
      },
    );
  }

  testWidgets('390 px: apilado con secciones plegables', (tester) async {
    await _pump(tester, 390, rows: 4);
    expect(find.byKey(const ValueKey('calendar-panel')), findsNothing);
    expect(find.text('Agenda del día'), findsOneWidget);
    expect(find.text('Esfuerzo por cliente'), findsOneWidget);
    expect(find.byType(ExpansionTile), findsNWidgets(2));
    // La agenda va abierta por defecto; el esfuerzo, plegado.
    expect(find.text('AGENDA'), findsOneWidget);
    final effortTile = tester.widget<ExpansionTile>(
      find.byType(ExpansionTile).last,
    );
    expect(effortTile.initiallyExpanded, isFalse);
  });
}
