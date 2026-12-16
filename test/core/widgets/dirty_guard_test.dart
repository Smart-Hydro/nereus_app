import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/widgets/dirty_guard.dart';

Future<NavigatorState> _openGuard(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => DirtyGuard(
                builder: (context, setDirty) => Center(
                  child: TextButton(
                    onPressed: () => setDirty(true),
                    child: const Text('editar'),
                  ),
                ),
              ),
            ),
          ),
          child: const Text('abrir'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
  return tester.state<NavigatorState>(find.byType(Navigator));
}

void main() {
  testWidgets('sin cambios cierra sin preguntar', (tester) async {
    final navigator = await _openGuard(tester);
    await navigator.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Cambios sin guardar'), findsNothing);
    expect(find.text('editar'), findsNothing);
  });

  testWidgets('con cambios pide confirmar antes de cerrar', (tester) async {
    final navigator = await _openGuard(tester);
    await tester.tap(find.text('editar'));
    await tester.pump();

    await navigator.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Cambios sin guardar'), findsOneWidget);

    await tester.tap(find.text('Seguir editando'));
    await tester.pumpAndSettle();
    expect(find.text('editar'), findsOneWidget);

    await navigator.maybePop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();
    expect(find.text('editar'), findsNothing);
  });
}
