import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/feedback/presentation/capture_editor.dart';

Future<Uint8List> _whiteImage() async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawColor(Colors.white, BlendMode.src);
  final picture = recorder.endRecording();
  final image = await picture.toImage(200, 100);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  image.dispose();
  return bytes!.buffer.asUint8List();
}

void main() {
  testWidgets('dibuja, deshace y aplana los datos ocultos en un PNG', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final input = await tester.runAsync(_whiteImage);
    CaptureResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await editCapture(context, input!);
            },
            child: const Text('Abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    final canvas = find.byKey(const ValueKey('capture-canvas'));
    Future<void> waitFor(bool Function() ready) async {
      for (var n = 0; n < 50 && !ready(); n++) {
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
      }
      expect(ready(), isTrue);
      await tester.pumpAndSettle();
    }

    await waitFor(() => canvas.evaluate().isNotEmpty);
    final box = tester.getRect(canvas);
    Future<void> mark(double y, double dy) async {
      await tester.dragFrom(
        box.topLeft + Offset(box.width * .2, box.height * y),
        Offset(box.width * .6, box.height * dy),
      );
      await tester.pumpAndSettle();
    }

    await mark(.2, 0);
    await mark(.35, 0);
    await tester.tap(find.byTooltip('Deshacer'));
    await tester.tap(find.text('Ocultar datos'));
    await tester.pumpAndSettle();
    await mark(.45, .4);
    await tester.tap(find.text('Aplicar'));
    await waitFor(() => result != null);
    expect(result!.bytes.length, lessThanOrEqualTo(3000000));
    final data = await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(result!.bytes);
      final image = (await codec.getNextFrame()).image;
      final pixels = await image.toByteData();
      image.dispose();
      codec.dispose();
      return pixels;
    });
    int pixel(int y) => data!.getUint32((y * 200 + 100) * 4);
    expect(pixel(20), 0xef233cff);
    expect(pixel(35), 0xffffffff);
    expect(pixel(65), 0x000000ff);
  });

  testWidgets('cada marca lleva una nota numerada', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final input = await tester.runAsync(_whiteImage);
    CaptureResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await editCapture(context, input!);
            },
            child: const Text('Abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    final canvas = find.byKey(const ValueKey('capture-canvas'));
    for (var n = 0; n < 50 && canvas.evaluate().isEmpty; n++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }
    await tester.pumpAndSettle();
    final box = tester.getRect(canvas);
    await tester.dragFrom(
      box.topLeft + Offset(box.width * .2, box.height * .3),
      Offset(box.width * .5, 0),
    );
    await tester.pumpAndSettle();
    await tester.dragFrom(
      box.topLeft + Offset(box.width * .2, box.height * .6),
      Offset(box.width * .5, 0),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Nota de la marca 1'),
      'No carga',
    );
    await tester.pump();
    await tester.tap(find.text('Aplicar'));
    for (var n = 0; n < 50 && result == null; n++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }
    expect(result!.notes, ['1. No carga']);
  });
}
