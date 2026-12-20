import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/features/crm/data/crm_repository.dart';
import 'package:nereus_app/features/crm/presentation/stage_tasks_gate.dart';

class _Repo extends CrmRepository {
  _Repo() : super(dio: Dio());

  final reasons = <String?>[];

  @override
  Future<void> move({
    required String id,
    required String stageId,
    String? lostReasonId,
    String? lostReasonText,
    String? overrideReason,
  }) async {
    reasons.add(overrideReason);
    if (overrideReason == null) {
      throw const ApiError(
        message: 'Te faltan 2 tareas de «Levantamiento» para avanzar.',
        statusCode: 400,
        code: 'stage_tasks_pending',
        pendingTasks: ['Visitar planta', 'Medir caudal'],
      );
    }
  }
}

void main() {
  Future<bool?> open(WidgetTester tester, _Repo repo) async {
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await moveDealOrAsk(
              context,
              repo,
              id: 'o1',
              stageId: 's2',
            ),
            child: const Text('mover'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('mover'));
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('pide motivo y avanza igual', (tester) async {
    final repo = _Repo();
    await open(tester, repo);
    expect(find.text('Visitar planta'), findsOneWidget);
    expect(find.text('Medir caudal'), findsOneWidget);
    final go = find.widgetWithText(FilledButton, 'Avanzar igual');
    expect(tester.widget<FilledButton>(go).onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'El cliente ya aprobó');
    await tester.pump();
    await tester.tap(go);
    await tester.pumpAndSettle();
    expect(repo.reasons, [null, 'El cliente ya aprobó']);
  });

  testWidgets('cancelar no mueve la oportunidad', (tester) async {
    final repo = _Repo();
    await open(tester, repo);
    await tester.tap(find.text('Volver y cerrar tareas'));
    await tester.pumpAndSettle();
    expect(repo.reasons, [null]);
  });
}
