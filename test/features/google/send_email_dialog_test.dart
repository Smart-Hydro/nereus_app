import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/features/google/google_repository.dart';
import 'package:nereus_app/features/google/send_email_dialog.dart';

class _Repo extends GoogleRepository {
  _Repo({this.fail}) : super(dio: Dio());

  final ApiError? fail;
  final sent = <Map<String, String>>[];

  @override
  Future<void> sendLeadEmail({
    required String leadId,
    required String to,
    required String subject,
    required String body,
  }) async {
    if (fail != null) throw fail!;
    sent.add({'lead': leadId, 'to': to, 'subject': subject, 'body': body});
  }
}

Future<void> _open(WidgetTester tester, _Repo repo) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [googleRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showSendEmailDialog(
              context,
              leadId: 'l1',
              leadName: 'Luis',
              email: 'luis@acme.cl',
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('envía con el correo del prospecto ya puesto', (tester) async {
    final repo = _Repo();
    await _open(tester, repo);
    expect(find.text('luis@acme.cl'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Asunto'), 'Hola');
    await tester.enterText(find.widgetWithText(TextField, 'Mensaje'), 'Texto');
    await tester.tap(find.text('Enviar'));
    await tester.pumpAndSettle();
    expect(repo.sent.single['to'], 'luis@acme.cl');
    expect(repo.sent.single['subject'], 'Hola');
    expect(find.text('Correo a Luis'), findsNothing);
  });

  testWidgets('pide completar los campos', (tester) async {
    await _open(tester, _Repo());
    await tester.tap(find.text('Enviar'));
    await tester.pump();
    expect(
      find.text('Completa destinatario, asunto y mensaje.'),
      findsOneWidget,
    );
  });

  testWidgets('sin Google conectado ofrece conectarlo', (tester) async {
    await _open(
      tester,
      _Repo(
        fail: const ApiError(
          message: 'Conecta tu cuenta de Google para usar esta función.',
          statusCode: 409,
        ),
      ),
    );
    await tester.enterText(find.widgetWithText(TextField, 'Asunto'), 'Hola');
    await tester.enterText(find.widgetWithText(TextField, 'Mensaje'), 'Texto');
    await tester.tap(find.text('Enviar'));
    await tester.pumpAndSettle();
    expect(find.text('Conectar mi cuenta de Google'), findsOneWidget);
  });
}
