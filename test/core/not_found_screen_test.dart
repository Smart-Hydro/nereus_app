import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/routing/not_found_screen.dart';

void main() {
  testWidgets('una ruta inexistente muestra un mensaje en español', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: GoRouter(
          errorBuilder: (_, __) => const NotFoundScreen(),
          routes: [
            GoRoute(path: '/login', builder: (_, __) => const Text('Login')),
          ],
          initialLocation: '/no-existe',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No encontramos esta página'), findsOneWidget);
    expect(find.textContaining('GoException'), findsNothing);
    await tester.tap(find.text('Ir al inicio'));
    await tester.pumpAndSettle();
    expect(find.text('Login'), findsOneWidget);
  });
}
