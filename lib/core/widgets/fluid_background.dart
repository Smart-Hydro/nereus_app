import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Fondo de agua en tiempo real (shader de GPU, `shaders/fluid.frag`): luz
/// cáustica bajo una superficie con oleaje; el mouse o el dedo dejan una
/// estela continua.
/// Dibuja detrás de [child].
///
/// Cuida el rendimiento: limita los cuadros por segundo, se detiene cuando la
/// pantalla no está visible (los `Ticker` respetan `TickerMode`) y mientras el
/// shader carga muestra [placeholder] (color liso, sin parpadeo) y si no se
/// puede cargar, usa [fallback]. Al estar listo, el agua entra con un fundido.
class FluidBackground extends StatefulWidget {
  const FluidBackground({
    super.key,
    required this.child,
    required this.fallback,
    this.placeholder,
    this.intensity = 1,
    this.speed = 1,
    this.mouse = 1,
    this.fps = 30,
    this.resolution = 0.6,
  });

  final Widget child;

  /// Lo que se muestra mientras carga el shader o si no está disponible.
  final Widget Function(Widget child) fallback;

  /// Color liso mientras carga el shader. Sin valor, se usa [fallback].
  final Color? placeholder;

  /// 0..1: fuerza visual del efecto (el login usa 1, la app mucho menos).
  final double intensity;

  /// Velocidad del flujo (1 = login; dentro de la app va mucho más lento).
  final double speed;

  /// Fuerza de la estela que deja el puntero (0..1; 0 = no reacciona).
  final double mouse;

  /// Tope de cuadros por segundo del fondo.
  final int fps;

  /// Escala de render respecto al tamaño lógico (0..1). El agua se dibuja más
  /// chica y se estira con filtrado: mucho más barato y no se nota.
  final double resolution;

  static Future<ui.FragmentProgram>? _program;

  static Future<ui.FragmentProgram> _load() =>
      _program ??= ui.FragmentProgram.fromAsset('shaders/fluid.frag');

  /// Carga el shader antes de la primera pantalla para que el login no
  /// parpadee al recargar.
  static void preload() {
    _load().ignore();
  }

  @override
  State<FluidBackground> createState() => _FluidBackgroundState();
}

/// Una muestra de la estela: dónde pasó el puntero, cuándo y con qué fuerza.
class _Sample {
  _Sample(this.pos, this.born, this.strength);
  final Offset pos;
  final double born;
  final double strength;
}

class _FluidBackgroundState extends State<FluidBackground>
    with SingleTickerProviderStateMixin {
  static const _maxSamples = 12; // debe calzar con uT0..uT11 del shader
  static const _sampleGap = 0.1; // segundos entre muestras de la estela
  static const _sampleLife = _maxSamples * _sampleGap;

  final _frame = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker(_onTick);
  ui.FragmentShader? _shader;
  bool _failed = false;

  Size _size = Size.zero;
  final List<_Sample> _trail = [];
  Offset? _pointer;
  Offset? _lastSampled;
  double _lastSampleAt = -1;
  double _speed = 0;
  double _boost = 0; // golpe de un clic, se suma a la próxima muestra
  Duration _last = Duration.zero;
  double _clock = 0; // tiempo real, para la estela
  double _time = 0; // tiempo del flujo (escalado por la velocidad)

  // Resolución adaptativa: si los cuadros llegan tarde, el agua se dibuja más
  // chica; con holgura vuelve de a poco a la resolución pedida.
  static const _minResolution = 0.3;
  late double _scale = widget.resolution;
  double _avgGap = 0;
  int _calm = 0;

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
          if (mounted) setState(() => _failed = true);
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
    // Tolerancia del 20 %: a 60 Hz el intervalo de pantalla oscila un poco y
    // sin margen se saltaría la mitad de los cuadros.
    final minGap = Duration(microseconds: 800000 ~/ widget.fps);
    if (elapsed - _last < minGap) return;
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _adapt(dt);
    _clock += dt;
    _time += dt * widget.speed;
    _sample();
    _trail.removeWhere((s) => _clock - s.born > _sampleLife);
    _frame.value = _time;
  }

  void _adapt(double dt) {
    // Saltos grandes (pestaña oculta, pausa) no cuentan como lentitud.
    if (dt > 0.5) return;
    final target = 1 / widget.fps;
    _avgGap = _avgGap == 0 ? dt : _avgGap * 0.9 + dt * 0.1;
    if (_avgGap > target * 1.35 && _scale > _minResolution) {
      _scale = math.max(_minResolution, _scale * 0.85);
      _avgGap = target;
      _calm = 0;
    } else if (_avgGap < target * 1.1 && _scale < widget.resolution) {
      // Sube recién tras ~3 s estables, para no oscilar.
      if (++_calm > widget.fps * 3) {
        _scale = math.min(widget.resolution, _scale * 1.08);
        _calm = 0;
      }
    } else {
      _calm = 0;
    }
  }

  /// Toma una muestra de la estela a intervalos fijos de tiempo. La fuerza
  /// sale de la velocidad del puntero: quieto, el agua se calma.
  void _sample() {
    final pointer = _pointer;
    if (pointer == null || widget.mouse <= 0) return;
    if (_clock - _lastSampleAt < _sampleGap) return;
    final prev = _lastSampled ?? pointer;
    final dt = _lastSampleAt < 0 ? _sampleGap : _clock - _lastSampleAt;
    final instant = (pointer - prev).distance / dt; // pantallas por segundo
    // Velocidad suavizada: la estela no da saltos de fuerza.
    _speed = _speed * 0.5 + instant * 0.5;
    final speed = _speed;
    _lastSampled = pointer;
    _lastSampleAt = _clock;
    final strength =
        ((speed * 1.6).clamp(0.0, 0.7) + _boost).clamp(0.0, 1.0) * widget.mouse;
    _boost = 0;
    if (strength < 0.02) {
      // Sin movimiento: corta la estela para no unir trazos separados.
      if (_trail.isNotEmpty && _trail.last.strength > 0) {
        _trail.add(_Sample(pointer, _clock, 0));
      }
    } else {
      _trail.add(_Sample(pointer, _clock, strength));
    }
    while (_trail.length > _maxSamples) {
      _trail.removeAt(0);
    }
  }

  void _point(PointerEvent event) {
    if (_size.isEmpty) return;
    _pointer = Offset(
      (event.localPosition.dx / _size.width).clamp(0, 1),
      (event.localPosition.dy / _size.height).clamp(0, 1),
    );
  }

  void _press(PointerEvent event) {
    _point(event);
    _boost = 0.8;
    _lastSampleAt = -1; // la muestra del clic sale en el próximo cuadro
  }

  void _leave(PointerEvent event) {
    _pointer = null;
    _lastSampled = null;
    _speed = 0;
  }

  List<double> _trailUniforms() {
    final values = List<double>.filled(_maxSamples * 4, 0);
    // La punta de la estela va pegada al puntero (muestra viva, edad 0).
    final pointer = _pointer;
    final samples = [
      ..._trail,
      if (pointer != null && _trail.isNotEmpty && _trail.last.strength > 0)
        _Sample(pointer, _clock, _trail.last.strength),
    ];
    final visible = samples.length > _maxSamples
        ? samples.sublist(samples.length - _maxSamples)
        : samples;
    // Las más nuevas al final.
    final offset = _maxSamples - visible.length;
    for (var i = 0; i < visible.length; i++) {
      final s = visible[i];
      final j = (offset + i) * 4;
      values[j] = s.pos.dx;
      values[j + 1] = s.pos.dy;
      values[j + 2] = _clock - s.born;
      values[j + 3] = s.strength;
    }
    return values;
  }

  @override
  Widget build(BuildContext context) {
    final shader = _shader;
    if (shader == null) {
      final color = widget.placeholder;
      if (_failed || color == null) return widget.fallback(widget.child);
      return ColoredBox(color: color, child: widget.child);
    }
    final dark = Theme.of(context).brightness == Brightness.dark;

    return LayoutBuilder(
      builder: (context, constraints) {
        _size = constraints.biggest;
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerHover: _point,
          onPointerMove: _point,
          onPointerDown: _press,
          onPointerUp: (e) {
            // Con mouse la estela sigue al soltar; con el dedo termina.
            if (e.kind != PointerDeviceKind.mouse) _leave(e);
          },
          onPointerCancel: _leave,
          child: MouseRegion(
            opaque: false,
            onExit: _leave,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (widget.placeholder != null)
                  ColoredBox(color: widget.placeholder!),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOut,
                  builder: (context, opacity, child) =>
                      Opacity(opacity: opacity, child: child),
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _FluidPainter(
                        shader: shader,
                        frame: _frame,
                        trail: _trailUniforms,
                        dark: dark,
                        intensity: widget.intensity,
                        resolution: () => _scale,
                      ),
                    ),
                  ),
                ),
                widget.child,
              ],
            ),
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
    required this.trail,
    required this.dark,
    required this.intensity,
    required this.resolution,
  }) : super(repaint: frame);

  final ui.FragmentShader shader;
  final ValueNotifier<double> frame;
  final List<double> Function() trail;
  final bool dark;
  final double intensity;
  final double Function() resolution;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final resolution = this.resolution();
    // El agua es blanda: se dibuja a menor resolución y se escala con
    // filtrado. Son varias veces menos pixeles que pintar la pantalla entera.
    final w = math.max(1, (size.width * resolution).round());
    final h = math.max(1, (size.height * resolution).round());
    shader
      ..setFloat(0, w.toDouble())
      ..setFloat(1, h.toDouble())
      ..setFloat(2, frame.value)
      ..setFloat(3, dark ? 1 : 0)
      ..setFloat(4, intensity);
    final values = trail();
    for (var i = 0; i < values.length; i++) {
      shader.setFloat(5 + i, values[i]);
    }
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..shader = shader,
    );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(w, h);
    picture.dispose();
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
    // La imagen queda retenida por el cuadro dibujado; se suelta el handle.
    image.dispose();
  }

  @override
  bool shouldRepaint(_FluidPainter old) =>
      old.dark != dark || old.intensity != intensity || old.shader != shader;
}
