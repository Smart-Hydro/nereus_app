import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/features/feedback/presentation/feedback_center.dart';

class _Inbox {
  bool manager = false;
  FormData? sent;
  Map<String, dynamic>? changes;
  final items = <Map<String, dynamic>>[];
  final report = <String, dynamic>{
    'title': 'Orden del tablero',
    'kind': 'IDEA',
    'description': 'Quiero ordenar las columnas',
    'screen': 'Prospectos',
    'author': 'Prueba',
    'status': 'PLANNED',
    'id': '123',
    'eta': '2027-03-12',
    'response': 'Lo revisamos con el equipo.',
  };
  Future<void> open(WidgetTester tester) async {
    final page = GlobalKey();
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.method == 'POST') {
              sent = options.data as FormData;
              items.add(report);
            } else if (options.method == 'PATCH') {
              expect(options.path, '/api/support/feedback/123/');
              changes = options.data as Map<String, dynamic>;
            }
            handler.resolve(
              Response<dynamic>(
                requestOptions: options,
                statusCode: 200,
                data: {'items': items, 'can_manage': manager},
              ),
            );
          },
        ),
      );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [dioProvider.overrideWithValue(dio)],
        child: MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                RepaintBoundary(
                  key: page,
                  child: const ColoredBox(
                    color: Colors.blue,
                    child: SizedBox(
                      width: 280,
                      height: 140,
                      child: Text('Tablero'),
                    ),
                  ),
                ),
                Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) =>
                          FeedbackCenter(screen: 'Prospectos', page: page),
                    ),
                    child: const Text('Abrir'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
  }
}

Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
  }
  expect(finder, findsOneWidget);
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets(
    'captura la pantalla, requiere aprobación y adjunta solo el PNG confirmado',
    (tester) async {
      final inbox = _Inbox();
      await inbox.open(tester);
      await tester.tap(find.text('Nuevo reporte'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mejora'));
      await tester.enterText(find.byType(TextField).first, 'Orden del tablero');
      await tester.enterText(
        find.byType(TextField).last,
        'Quiero ordenar las columnas',
      );
      final capture = find.text('Capturar pantalla');
      await tester.ensureVisible(capture);
      await tester.pumpAndSettle();
      await tester.tap(capture);
      await _waitFor(tester, find.byKey(const ValueKey('capture-canvas')));
      expect(inbox.sent, isNull);
      await tester.tap(find.text('Aplicar'));
      await _waitFor(tester, find.text('Quitar captura'));
      await tester.pumpAndSettle();
      expect(inbox.sent, isNull);
      await tester.tap(find.text('Enviar reporte'));
      await tester.pumpAndSettle();
      expect(inbox.sent!.files.single.key, 'screenshot');
      expect(inbox.sent!.files.single.value.filename, 'captura.png');
      expect(Map.fromEntries(inbox.sent!.fields), containsPair('kind', 'IDEA'));
      expect(
        Map.fromEntries(inbox.sent!.fields),
        containsPair('screen', 'Prospectos'),
      );
      expect(find.text('Orden del tablero'), findsOneWidget);
    },
  );
  testWidgets(
    'en móvil el autor ve respuesta y fecha sin controles de gestión',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final inbox = _Inbox();
      inbox.items.add(inbox.report);
      await inbox.open(tester);
      await tester.tap(find.text('Orden del tablero'));
      await tester.pumpAndSettle();
      expect(find.text('Lo revisamos con el equipo.'), findsOneWidget);
      expect(find.textContaining('Fecha estimada'), findsOneWidget);
      expect(find.text('Guardar cambios'), findsNothing);
    },
  );
  testWidgets('el administrador responde y marca resuelto', (tester) async {
    final inbox = _Inbox()..manager = true;
    inbox.items.add(inbox.report);
    await inbox.open(tester);
    await tester.tap(find.text('Orden del tablero'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resuelto').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Listo');
    await tester.tap(find.text('Guardar cambios'));
    await tester.pumpAndSettle();
    expect(inbox.changes, {'status': 'DONE', 'response': 'Listo', 'eta': null});
  });
}
