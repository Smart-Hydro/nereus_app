import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/presentation/lead_priority_chip.dart';

void main() {
  testWidgets('las cuatro urgencias quedan en una sola fila a 342 px', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(342, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: LeadPrioritySelector(value: 'NORMAL', onChanged: (_) {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final tops = <double>[];
    for (final label in ['Urgente', 'Alta', 'Normal', 'Baja']) {
      final finder = find.text(label);
      expect(finder, findsOneWidget);
      tops.add(tester.getTopLeft(finder).dy);
    }
    // Sin desbordes: flutter_test falla si el layout se corta.
    final spread =
        tops.reduce((a, b) => a > b ? a : b) -
        tops.reduce((a, b) => a < b ? a : b);
    expect(spread, lessThan(4));
  });
}
