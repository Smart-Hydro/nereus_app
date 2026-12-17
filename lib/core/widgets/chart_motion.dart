import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/motion.dart';

/// Entrada escalonada de un elemento de gráfico: entrega un progreso 0→1 con
/// retraso según [index]. Con los efectos apagados entrega 1 al instante.
class ChartReveal extends StatefulWidget {
  const ChartReveal({
    super.key,
    required this.index,
    required this.builder,
    this.animate = true,
  });

  final int index;
  final bool animate;
  final Widget Function(BuildContext context, double t) builder;

  @override
  State<ChartReveal> createState() => _ChartRevealState();
}

class _ChartRevealState extends State<ChartReveal>
    with SingleTickerProviderStateMixin {
  AnimationController? _c;
  late final bool _enabled = widget.animate && Motion.effectsEnabled(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c != null || !_enabled) return;
    final delay = Motion.stagger * widget.index.clamp(0, Motion.staggerMax * 2);
    final total = Motion.slow + delay;
    _c = AnimationController(vsync: this, duration: total)..forward();
    _curve = CurvedAnimation(
      parent: _c!,
      curve: Interval(
        delay.inMilliseconds / total.inMilliseconds,
        1,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  CurvedAnimation? _curve;

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = _curve;
    if (!_enabled || curve == null) return widget.builder(context, 1);
    return AnimatedBuilder(
      animation: curve,
      builder: (context, _) => widget.builder(context, curve.value),
    );
  }
}

/// Cifra que sube de 0 al valor. Sin efectos, muestra el valor final.
class CountUp extends StatelessWidget {
  const CountUp({
    super.key,
    required this.value,
    this.style,
    this.suffix = '',
    this.animate = true,
  });

  final num value;
  final TextStyle? style;
  final String suffix;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final enabled = animate && Motion.effectsEnabled(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: enabled ? Motion.slow : Duration.zero,
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text('${v.round()}$suffix', style: style),
    );
  }
}

/// Relleno con degradado de agua (azul → turquesa) para barras y columnas.
BoxDecoration waterFill({
  required Color from,
  required Color to,
  double radius = 6,
  bool vertical = false,
}) => BoxDecoration(
  borderRadius: BorderRadius.circular(radius),
  gradient: LinearGradient(
    begin: vertical ? Alignment.bottomCenter : Alignment.centerLeft,
    end: vertical ? Alignment.topCenter : Alignment.centerRight,
    colors: [from, to],
  ),
);
