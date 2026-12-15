import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/widgets/page_header.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: Column(children: [child])),
);

void main() {
  testWidgets(
    'en escritorio el título queda a la izquierda y las acciones a la derecha',
    (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _host(
          PageHeader(
            title: 'Prospectos',
            actions: [
              FilledButton(
                onPressed: () {},
                child: const Text('Nuevo prospecto'),
              ),
            ],
          ),
        ),
      );
      final title = tester.getTopLeft(find.text('Prospectos'));
      final action = tester.getTopRight(find.byType(FilledButton));
      expect(title.dx, lessThan(40));
      expect(action.dx, closeTo(1440 - 16, 1));
    },
  );

  testWidgets('Volver queda pegado al título y llama onBack', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var back = 0;
    await tester.pumpWidget(
      _host(PageHeader(title: 'Ficha', onBack: () => back++)),
    );
    final arrow = tester.getRect(find.byIcon(Icons.arrow_back_rounded));
    final title = tester.getTopLeft(find.text('Ficha'));
    expect(title.dx - arrow.right, lessThan(24));
    await tester.tap(find.byTooltip('Volver'));
    expect(back, 1);
  });

  testWidgets('en móvil las acciones bajan a su fila y no tapan el título', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        PageHeader(
          title: 'Una oportunidad con un título bastante largo',
          actions: [
            OutlinedButton(onPressed: () {}, child: const Text('Ficha 360')),
            FilledButton(onPressed: () {}, child: const Text('Editar')),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final titleBottom = tester
        .getBottomLeft(find.textContaining('Una oportunidad'))
        .dy;
    expect(
      tester.getTopLeft(find.byType(FilledButton)).dy,
      greaterThan(titleBottom),
    );
    expect(
      tester.getTopRight(find.byType(FilledButton)).dx,
      closeTo(390 - 16, 1),
    );
  });
}
