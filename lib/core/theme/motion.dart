import 'package:flutter/material.dart';

/// Preferencia de efectos visuales (agua, ondas, transiciones).
///
/// - [auto]: se activan salvo con "reducir movimiento" del sistema.
/// - [on]: siempre activos.
/// - [off]: desactivados (superficies y cambios secos, sin animación).
enum EffectsMode {
  auto,
  on,
  off;

  static EffectsMode parse(String? raw) => switch (raw) {
    'on' => EffectsMode.on,
    'off' => EffectsMode.off,
    _ => EffectsMode.auto,
  };
}

/// Tokens de duración y curvas. Un solo lugar para toda la animación de Kilde.
abstract final class Motion {
  static const Duration fast = Duration(milliseconds: 120);
  static const Duration base = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 420);
  static const Duration stagger = Duration(milliseconds: 30);
  static const int staggerMax = 8;

  static const Curve fastCurve = Curves.easeOut;
  static const Curve baseCurve = Curves.easeOutCubic;
  static const Curve slowCurve = Curves.easeInOutCubic;

  /// Decide si los efectos decorativos deben correr.
  static bool effectsEnabled(BuildContext context) {
    final mode = MotionScope.maybeOf(context) ?? EffectsMode.auto;
    return switch (mode) {
      EffectsMode.on => true,
      EffectsMode.off => false,
      EffectsMode.auto => !MediaQuery.of(context).disableAnimations,
    };
  }

  /// Duración efectiva: cero cuando los efectos están apagados.
  static Duration of(BuildContext context, Duration d) =>
      effectsEnabled(context) ? d : Duration.zero;
}

/// Expone la preferencia [EffectsMode] a todo el árbol.
class MotionScope extends InheritedWidget {
  const MotionScope({super.key, required this.mode, required super.child});

  final EffectsMode mode;

  static EffectsMode? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MotionScope>()?.mode;

  @override
  bool updateShouldNotify(MotionScope old) => old.mode != mode;
}
