import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/widgets/fluid_background.dart';

void main() {
  testWidgets(
    'muestra el respaldo mientras carga y siempre deja ver el contenido',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: FluidBackground(
            fallback: (child) => ColoredBox(
              key: const Key('respaldo'),
              color: Colors.white,
              child: child,
            ),
            child: const Center(child: Text('contenido')),
          ),
        ),
      );
      // Primer cuadro: el shader aún no carga, se ve el respaldo con el contenido.
      expect(find.byKey(const Key('respaldo')), findsOneWidget);
      expect(find.text('contenido'), findsOneWidget);

      // Con o sin shader disponible, el contenido nunca desaparece ni falla.
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('contenido'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('seguir el puntero no rompe nada', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: FluidBackground(
          fallback: (child) => child,
          child: const Center(child: Text('hola')),
        ),
      ),
    );
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(const Offset(200, 150));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('hola'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
