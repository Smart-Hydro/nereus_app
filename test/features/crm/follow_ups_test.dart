import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/data/crm_repository.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/follow_up_groups.dart';
import 'package:nereus_app/features/crm/presentation/follow_ups_panel.dart';

void main() {
  final rows = [
    const FollowUpItem(id: 'sin-fecha', description: 'Sin fecha'),
    FollowUpItem(
      id: 'tarde',
      description: 'Visita tarde',
      activityType: 'VISIT',
      scheduledAt: DateTime.utc(2027, 1, 9, 18),
      endAt: DateTime.utc(2027, 1, 9, 19, 30),
      assignedToName: 'Ana',
    ),
    FollowUpItem(
      id: 'pronto',
      description: 'Llamada pronto',
      scheduledAt: DateTime(2027, 1, 2, 9),
    ),
    FollowUpItem(
      id: 'vieja',
      description: 'Hecha antes',
      isCompleted: true,
      completedAt: DateTime(2026, 11),
    ),
    FollowUpItem(
      id: 'etapa',
      description: 'Cambio de etapa',
      activityType: 'STAGE_CHANGE',
      createdAt: DateTime(2026, 12),
    ),
  ];

  test('programadas por inicio y realizadas por término, lo último arriba', () {
    final groups = groupFollowUps(rows);
    expect(
      [for (final item in groups.scheduled) item.id],
      ['pronto', 'tarde', 'sin-fecha'],
    );
    expect([for (final item in groups.done) item.id], ['etapa', 'vieja']);
  });

  testWidgets('muestra ambos grupos, el rango horario y completa', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? completed;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: FollowUpsPanel(
              items: rows,
              loading: false,
              onAdd: () {},
              onComplete: (id) => completed = id,
              onDelete: null,
            ),
          ),
        ),
      ),
    );
    expect(find.text('Tareas programadas (3)'), findsOneWidget);
    expect(find.text('Tareas realizadas (2)'), findsOneWidget);
    expect(
      find.text('Visita · 09-01-2027 15:00–16:30 · Responsable Ana'),
      findsOneWidget,
    );
    // Lo ya hecho y los cambios de etapa no se pueden completar.
    expect(find.text('Completar'), findsNWidgets(3));
    await tester.tap(find.text('Completar').first);
    expect(completed, 'pronto');
  });

  testWidgets('cada grupo tiene su estado vacío', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: FollowUpsPanel(
            items: [],
            loading: false,
            onAdd: null,
            onComplete: null,
            onDelete: null,
          ),
        ),
      ),
    );
    expect(find.text('No hay tareas programadas.'), findsOneWidget);
    expect(find.text('Todavía no hay tareas realizadas.'), findsOneWidget);
  });

  test('una visita con rango viaja con inicio y término', () async {
    final capture = _Capture();
    final repo = CrmRepository(dio: Dio()..httpClientAdapter = capture);
    await repo.createActivity(
      opportunityId: 'o-1',
      activityType: 'VISIT',
      description: 'Terreno',
      scheduledAt: DateTime.utc(2027, 1, 9, 15),
      endAt: DateTime.utc(2027, 1, 9, 16),
    );
    final data = Map<String, dynamic>.from(capture.last!.data as Map);
    expect(data['activity_type'], 'VISIT');
    expect(data['scheduled_at'], '2027-01-09T15:00:00.000Z');
    expect(data['end_at'], '2027-01-09T16:00:00.000Z');
  });
}

class _Capture implements HttpClientAdapter {
  RequestOptions? last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    last = options;
    return ResponseBody.fromString(
      jsonEncode({'id': 'a-1'}),
      201,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
