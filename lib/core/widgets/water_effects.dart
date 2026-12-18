import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/motion.dart';
import 'package:nereus_app/core/theme/tokens.dart';

/// Onda circular al tocar o al soltar algo. Con los efectos apagados no hace
/// nada y no crea animaciones.
class WaterRipple extends StatefulWidget {
  const WaterRipple({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  State<WaterRipple> createState() => WaterRippleState();
}

class WaterRippleState extends State<WaterRipple>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Motion.slow + const Duration(milliseconds: 180),
  );
  Offset _origin = Offset.zero;

  /// Lanza una onda desde [local] (coordenadas de este widget).
  void splash(Offset local) {
    if (!Motion.effectsEnabled(context)) return;
    _origin = local;
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final core = Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _c,
                builder: (_, _) => _c.isAnimating
                    ? CustomPaint(
                        painter: _RipplePainter(_origin, _c.value),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ],
    );
    if (widget.onTap == null) return core;
    return Listener(
      onPointerDown: (e) => splash(e.localPosition),
      child: core,
    );
  }
}

class _RipplePainter extends CustomPainter {
  _RipplePainter(this.origin, this.t);

  final Offset origin;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final maxR = math.sqrt(size.width * size.width + size.height * size.height);
    for (var ring = 0; ring < 2; ring++) {
      final local = ((t - ring * 0.18) / (1 - ring * 0.18)).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final eased = Curves.easeOutCubic.transform(local);
      final alpha = (1 - local) * (ring == 0 ? 0.32 : 0.2);
      final rect = Rect.fromCircle(center: origin, radius: eased * maxR * 0.6);
      canvas
        ..drawCircle(
          origin,
          eased * maxR * 0.6,
          Paint()
            ..shader = RadialGradient(
              colors: [
                NereusTokens.hydroBlue.withValues(alpha: 0),
                NereusTokens.hydroBlue.withValues(alpha: alpha * 0.35),
              ],
            ).createShader(rect),
        )
        ..drawCircle(
          origin,
          eased * maxR * 0.6,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = (ring == 0 ? NereusTokens.hydroBlue : NereusTokens.mint)
                .withValues(alpha: alpha),
        );
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) => old.t != t || old.origin != origin;
}

/// Revela el contenido con un borde ondulado que sube cada vez que cambia
/// [trigger]. Solo se anima en el cambio; el resto del tiempo no recorta nada.
class TideReveal extends StatefulWidget {
  const TideReveal({super.key, required this.trigger, required this.child});

  final Object trigger;
  final Widget child;

  @override
  State<TideReveal> createState() => _TideRevealState();
}

class _TideRevealState extends State<TideReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Motion.slow,
    value: 1,
  );

  @override
  void didUpdateWidget(TideReveal old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger && Motion.effectsEnabled(context)) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) {
        if (_c.isCompleted) return child!;
        final t = Motion.slowCurve.transform(_c.value);
        return Opacity(
          opacity: (0.4 + t * 0.6).clamp(0.0, 1.0),
          child: ClipPath(clipper: _TideClipper(t), child: child),
        );
      },
    );
  }
}

class _TideClipper extends CustomClipper<Path> {
  _TideClipper(this.t);

  final double t;

  @override
  Path getClip(Size size) {
    // El nivel sube de abajo hacia arriba con un borde de ola que se aplana.
    final amp = 14 * (1 - t);
    final level = size.height * (1 - t);
    final path = Path()..moveTo(0, size.height);
    path.lineTo(0, level);
    const steps = 24;
    for (var i = 0; i <= steps; i++) {
      final x = size.width * i / steps;
      path.lineTo(
        x,
        level + math.sin(i / steps * math.pi * 4 + t * 6) * amp - amp,
      );
    }
    path
      ..lineTo(size.width, size.height)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(_TideClipper old) => old.t != t;
}
