import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/theme/motion.dart';
import 'package:nereus_app/core/widgets/section_block.dart';
import 'package:nereus_app/core/widgets/water_effects.dart';
import 'package:nereus_app/core/widgets/skeleton.dart';

Widget _wrap(Widget child, {EffectsMode mode = EffectsMode.auto}) =>
    MaterialApp(
      home: MotionScope(
        mode: mode,
        child: Scaffold(body: child),
      ),
    );

void main() {
  test('EffectsMode.parse', () {
    expect(EffectsMode.parse('on'), EffectsMode.on);
    expect(EffectsMode.parse('off'), EffectsMode.off);
    expect(EffectsMode.parse(null), EffectsMode.auto);
  });

  testWidgets('efectos apagados: duración cero y skeleton sin animar', (
    tester,
  ) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (c) {
            ctx = c;
            return KildeSkeletons.rows(count: 2);
          },
        ),
        mode: EffectsMode.off,
      ),
    );
    expect(Motion.effectsEnabled(ctx), isFalse);
    expect(Motion.of(ctx, Motion.base), Duration.zero);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('efectos activos: skeleton anima y no desborda', (tester) async {
    await tester.pumpWidget(
      _wrap(KildeSkeletons.kanban(), mode: EffectsMode.on),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.hasRunningAnimations, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SectionBlock muestra título y contenido', (tester) async {
    await tester.pumpWidget(
      _wrap(const SectionBlock(title: 'Embudo', child: Text('contenido'))),
    );
    expect(find.text('Embudo'), findsOneWidget);
    expect(find.text('contenido'), findsOneWidget);
  });

  testWidgets('marea: anima al cambiar el trigger y termina', (tester) async {
    Widget build(int t) => _wrap(
      TideReveal(trigger: t, child: const Text('contenido')),
      mode: EffectsMode.on,
    );
    await tester.pumpWidget(build(0));
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(build(1));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(find.text('contenido'), findsOneWidget);
  });

  testWidgets('onda: splash no anima con efectos apagados', (tester) async {
    final key = GlobalKey<WaterRippleState>();
    await tester.pumpWidget(
      _wrap(
        WaterRipple(key: key, child: const SizedBox(width: 50, height: 50)),
        mode: EffectsMode.off,
      ),
    );
    key.currentState!.splash(const Offset(10, 10));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });
}
