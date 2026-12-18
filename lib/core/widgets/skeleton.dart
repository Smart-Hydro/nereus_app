import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/motion.dart';
import 'package:nereus_app/core/theme/tokens.dart';

/// Un único controlador de brillo por árbol: todas las barras comparten
/// la misma ola y no se crea un `AnimationController` por elemento.
class SkeletonScope extends StatefulWidget {
  const SkeletonScope({super.key, required this.child});

  final Widget child;

  static Animation<double>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SkeletonInherited>()?.anim;

  @override
  State<SkeletonScope> createState() => _SkeletonScopeState();
}

class _SkeletonScopeState extends State<SkeletonScope>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.effectsEnabled(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _SkeletonInherited(
    anim: _c,
    child: RepaintBoundary(child: widget.child),
  );
}

class _SkeletonInherited extends InheritedWidget {
  const _SkeletonInherited({required this.anim, required super.child});

  final Animation<double> anim;

  @override
  bool updateShouldNotify(_SkeletonInherited old) => old.anim != anim;
}

/// Barra de carga con la forma del contenido real. Con efectos apagados
/// queda en tono fijo.
class Skeleton extends StatelessWidget {
  const Skeleton({
    super.key,
    this.width,
    this.height = 14,
    this.radius = NereusTokens.radiusSm,
  });

  const Skeleton.circle({super.key, double size = 32})
    : width = size,
      height = size,
      radius = 999;

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = dark ? NereusTokens.darkRaised : NereusTokens.surface2;
    final hi = dark ? NereusTokens.darkLine : NereusTokens.line;
    final anim = SkeletonScope.maybeOf(context);
    final shape = BorderRadius.circular(radius);
    if (anim == null || !Motion.effectsEnabled(context)) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(color: base, borderRadius: shape),
      );
    }
    return AnimatedBuilder(
      animation: anim,
      builder: (context, _) {
        // Ola en diagonal con perfil sinusoidal.
        final t = anim.value;
        final x = -1.5 + 3 * t;
        return Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            borderRadius: shape,
            gradient: LinearGradient(
              begin: Alignment(x - 1, -0.4),
              end: Alignment(x + 1, 0.4),
              colors: [base, hi, base],
              stops: const [0.25, 0.5, 0.75],
            ),
          ),
        );
      },
    );
  }
}

/// Skeletons con la forma real de las vistas de Prospectos.
abstract final class KildeSkeletons {
  static Widget kanban() => SkeletonScope(
    child: Padding(
      padding: const EdgeInsets.all(NereusTokens.spaceMd),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var c = 0; c < 4; c++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: NereusTokens.spaceMd),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Skeleton(width: 120, height: 16),
                    const SizedBox(height: 12),
                    for (var i = 0; i < 3; i++) ...const [
                      Skeleton(height: 84, radius: NereusTokens.radiusMd),
                      SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );

  static Widget rows({int count = 8}) => SkeletonScope(
    child: Padding(
      padding: const EdgeInsets.all(NereusTokens.spaceMd),
      child: Column(
        children: [
          for (var i = 0; i < count; i++)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Skeleton.circle(size: 28),
                  SizedBox(width: 12),
                  Expanded(child: Skeleton(height: 14)),
                  SizedBox(width: 24),
                  Skeleton(width: 90, height: 14),
                ],
              ),
            ),
        ],
      ),
    ),
  );

  static Widget indicators() => SkeletonScope(
    child: Padding(
      padding: const EdgeInsets.all(NereusTokens.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 0; i < 4; i++)
                const Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Skeleton(width: 70, height: 12),
                        SizedBox(height: 8),
                        Skeleton(width: 90, height: 28),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 28),
          const Row(
            children: [
              Expanded(child: Skeleton(height: 180)),
              SizedBox(width: 24),
              Expanded(child: Skeleton(height: 180)),
            ],
          ),
        ],
      ),
    ),
  );
}
