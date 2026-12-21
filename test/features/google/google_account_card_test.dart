import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/google/google_account_card.dart';
import 'package:nereus_app/features/google/google_repository.dart';

Future<void> _pump(WidgetTester tester, GoogleStatus status) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [googleStatusProvider.overrideWith((ref) async => status)],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(body: GoogleAccountCard()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('can_connect cae a configured si la API es antigua', () {
    final old = GoogleStatus.fromJson(const {
      'configured': true,
      'connected': false,
    });
    expect(old.canConnect, isTrue);
    final now = GoogleStatus.fromJson(const {
      'configured': true,
      'can_connect': false,
      'connected': true,
      'mode': 'delegated',
    });
    expect(now.canConnect, isFalse);
    expect(now.canDisconnect, isFalse);
  });

  testWidgets('sin configurar en el servidor no ofrece conectar', (
    tester,
  ) async {
    await _pump(
      tester,
      const GoogleStatus(configured: false, connected: false),
    );
    expect(find.text('Conectar'), findsNothing);
    expect(find.textContaining('administrador'), findsOneWidget);
  });

  testWidgets('se puede conectar: muestra el botón', (tester) async {
    await _pump(
      tester,
      const GoogleStatus(configured: true, connected: false, canConnect: true),
    );
    expect(find.text('Conectar'), findsOneWidget);
  });

  testWidgets('conexión personal: muestra la cuenta y Desconectar', (
    tester,
  ) async {
    await _pump(
      tester,
      const GoogleStatus(
        configured: true,
        connected: true,
        canConnect: true,
        mode: 'personal',
        email: 'ana@smarthydro.cl',
      ),
    );
    expect(find.textContaining('ana@smarthydro.cl'), findsOneWidget);
    expect(find.text('Desconectar'), findsOneWidget);
  });

  testWidgets('delegada por el dominio: sin acciones', (tester) async {
    await _pump(
      tester,
      const GoogleStatus(
        configured: true,
        connected: true,
        mode: 'delegated',
        email: 'ana@smarthydro.cl',
      ),
    );
    expect(find.text('Desconectar'), findsNothing);
    expect(find.text('Conectar'), findsNothing);
  });
}
