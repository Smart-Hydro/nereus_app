import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Fondo de fluido en tiempo real (shader de GPU, `shaders/fluid.frag`) que
/// reacciona al mouse o al dedo. Dibuja detrás de [child].
///
/// Cuida el rendimiento: limita los cuadros por segundo, se detiene cuando la
/// pantalla no está visible (los `Ticker` respetan `TickerMode`) y mientras el
/// shader carga, o si no se puede cargar, usa [fallback].
class FluidBackground extends StatefulWidget {
  const FluidBackground({
    super.key,
    required this.child,
    required this.fallback,
    this.intensity = 1,
    this.fps = 30,
  });

  final Widget child;

  /// Lo que se muestra mientras carga el shader o si no está disponible.
  final Widget Function(Widget child) fallback;

  /// 0..1: fuerza visual del efecto (el login usa 1, la app mucho menos).
  final double intensity;

  /// Tope de cuadros por segundo del fondo.
  final int fps;

  static Future<ui.FragmentProgram>? _program;

  static Future<ui.FragmentProgram> _load() =>
      _program ??= ui.FragmentProgram.fromAsset('shaders/fluid.frag');

  @override
  State<FluidBackground> createState() => _FluidBackgroundState();
}

class _FluidBackgroundState extends State<FluidBackground>
    with SingleTickerProviderStateMixin {
  final _frame = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker(_onTick);
  ui.FragmentShader? _shader;

  Size _size = Size.zero;
  Offset _target = const Offset(0.5, 0.5);
  Offset _mouse = const Offset(0.5, 0.5);
  Offset _vel = Offset.zero;
  bool _hasPointer = false;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    FluidBackground._load()
        .then((program) {
          if (!mounted) return;
          setState(() => _shader = program.fragmentShader());
          _ticker.start();
        })
        .catchError((Object _) {
          // Sin shader se queda el fondo de respaldo.
        });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    _shader?.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final minGap = Duration(microseconds: 1000000 ~/ widget.fps);
    if (elapsed - _last < minGap) return;
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;

    // El punto sigue al puntero con inercia; la velocidad se apaga sola.
    final next = Offset.lerp(
      _mouse,
      _target,
      1 - math.pow(0.0008, dt).toDouble(),
    )!;
    final instant = (next - _mouse) / (dt <= 0 ? 1 : dt);
    _vel = Offset.lerp(_vel, instant, 1 - math.pow(0.02, dt).toDouble())!;
    _mouse = next;
    _frame.value = elapsed.inMicroseconds / 1e6;
  }

  void _point(PointerEvent event) {
    if (_size.isEmpty) return;
    _target = Offset(
      (event.localPosition.dx / _size.width).clamp(0, 1),
      (event.localPosition.dy / _size.height).clamp(0, 1),
    );
    if (!_hasPointer) {
      _hasPointer = true;
      _mouse = _target;
    }
  }

  @override
  Widget build(BuildContext context) {
    final shader = _shader;
    if (shader == null) return widget.fallback(widget.child);
    final dark = Theme.of(context).brightness == Brightness.dark;

    return LayoutBuilder(
      builder: (context, constraints) {
        _size = constraints.biggest;
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerHover: _point,
          onPointerMove: _point,
          onPointerDown: _point,
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: CustomPaint(
                  painter: _FluidPainter(
                    shader: shader,
                    frame: _frame,
                    mouse: () => _mouse,
                    velocity: () => _vel,
                    dark: dark,
                    intensity: widget.intensity,
                  ),
                ),
              ),
              widget.child,
            ],
          ),
        );
      },
    );
  }
}

class _FluidPainter extends CustomPainter {
  _FluidPainter({
    required this.shader,
    required this.frame,
    required this.mouse,
    required this.velocity,
    required this.dark,
    required this.intensity,
  }) : super(repaint: frame);

  final ui.FragmentShader shader;
  final ValueNotifier<double> frame;
  final Offset Function() mouse;
  final Offset Function() velocity;
  final bool dark;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    final m = mouse();
    final v = velocity();
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, frame.value)
      ..setFloat(3, m.dx)
      ..setFloat(4, m.dy)
      ..setFloat(5, v.dx)
      ..setFloat(6, v.dy)
      ..setFloat(7, dark ? 1 : 0)
      ..setFloat(8, intensity);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_FluidPainter old) =>
      old.dark != dark || old.intensity != intensity || old.shader != shader;
}
