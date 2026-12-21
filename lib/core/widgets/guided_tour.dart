import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nereus_app/core/theme/tokens.dart';

/// Una parada del recorrido guiado.
///
/// [target] apunta al widget real que se ilumina; sin target, la tarjeta sale
/// al centro. [onEnter] prepara la pantalla antes de mostrar la parada (por
/// ejemplo, cambiar de pestaña). [bullets] son puntos cortos bajo el texto.
class TourStop {
  const TourStop({
    required this.title,
    required this.body,
    this.target,
    this.onEnter,
    this.bullets = const [],
    this.icon,
  });

  final String title;
  final String body;
  final GlobalKey? target;
  final FutureOr<void> Function()? onEnter;
  final List<String> bullets;
  final IconData? icon;
}

/// Muestra un recorrido paso a paso sobre la pantalla actual: oscurece todo,
/// ilumina el elemento de cada parada y explica para qué sirve.
///
/// Flechas ← → avanzan y retroceden; Esc sale. Devuelve `true` si se terminó.
Future<bool> showGuidedTour(
  BuildContext context, {
  required String name,
  required List<TourStop> stops,
}) async {
  if (stops.isEmpty) return false;
  final done = await showGeneralDialog<bool>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: false,
    barrierLabel: 'Recorrido de $name',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (_, __, ___) => _GuidedTour(name: name, stops: stops),
    transitionBuilder: (_, animation, __, child) =>
        FadeTransition(opacity: animation, child: child),
  );
  return done ?? false;
}

class _GuidedTour extends StatefulWidget {
  const _GuidedTour({required this.name, required this.stops});

  final String name;
  final List<TourStop> stops;

  @override
  State<_GuidedTour> createState() => _GuidedTourState();
}

class _GuidedTourState extends State<_GuidedTour>
    with SingleTickerProviderStateMixin {
  int _index = 0;
  bool _preparing = true;
  Rect? _hole;
  // Sigue al elemento unos instantes mientras la pantalla se acomoda
  // (cambio de pestaña, scroll, animaciones de entrada).
  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..addListener(_measure);
  final _focus = FocusNode();

  TourStop get _stop => widget.stops[_index];
  bool get _last => _index == widget.stops.length - 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _go(0));
  }

  @override
  void dispose() {
    _settle.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _go(int index) async {
    if (index < 0 || index >= widget.stops.length) return;
    setState(() {
      _index = index;
      _preparing = true;
    });
    final stop = widget.stops[index];
    try {
      await stop.onEnter?.call();
    } on Object {
      // Si la preparación falla, la parada se muestra igual, al centro.
    }
    if (!mounted || _index != index) return;
    // Espera a que la pantalla de abajo termine de construirse.
    await Future<void>.delayed(const Duration(milliseconds: 60));
    final targetContext = stop.target?.currentContext;
    if (targetContext != null && targetContext.mounted) {
      try {
        await Scrollable.ensureVisible(
          targetContext,
          alignment: 0.3,
          duration: const Duration(milliseconds: 250),
        );
      } on Object {
        // Sin scroll alrededor: no hace falta moverlo.
      }
    }
    if (!mounted || _index != index) return;
    setState(() => _preparing = false);
    _measure();
    unawaited(_settle.forward(from: 0));
    _focus.requestFocus();
  }

  void _measure() {
    final box = _stop.target?.currentContext?.findRenderObject();
    Rect? rect;
    if (box is RenderBox && box.attached && box.hasSize) {
      final origin = box.localToGlobal(Offset.zero);
      rect = (origin & box.size).inflate(6);
      final screen = Offset.zero & MediaQuery.sizeOf(context);
      rect = rect.intersect(screen);
      if (rect.width <= 0 || rect.height <= 0) rect = null;
    }
    if (rect != _hole) setState(() => _hole = rect);
  }

  void _exit({bool finished = false}) =>
      Navigator.of(context, rootNavigator: true).pop(finished);

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      _exit();
    } else if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.enter) {
      _last ? _exit(finished: true) : _go(_index + 1);
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      _go(_index - 1);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final hole = _preparing ? null : _hole;
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            // Bloquea la pantalla de abajo mientras dura el recorrido.
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {},
                child: TweenAnimationBuilder<Rect?>(
                  // Sin elemento, el foco se encoge al centro (el tween no admite nulos).
                  tween: RectTween(
                    end:
                        hole ??
                        Rect.fromCenter(
                          center: size.center(Offset.zero),
                          width: 0,
                          height: 0,
                        ),
                  ),
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  builder: (context, rect, _) => CustomPaint(
                    painter: _ScrimPainter(
                      hole: hole == null ? null : rect,
                      ring: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              ),
            ),
            _placeCard(
              size,
              hole,
              _TourCard(
                key: ValueKey(_index),
                stop: _stop,
                index: _index,
                total: widget.stops.length,
                name: widget.name,
                busy: _preparing,
                onBack: _index == 0 ? null : () => _go(_index - 1),
                onNext: _last
                    ? () => _exit(finished: true)
                    : () => _go(_index + 1),
                onExit: _exit,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// La tarjeta va debajo del elemento si cabe; si no, arriba; si tampoco, al
  /// lado o al centro.
  Widget _placeCard(Size size, Rect? hole, Widget card) {
    const margin = 16.0;
    final width = math.min<double>(420, size.width - margin * 2);
    if (hole == null) {
      return Center(
        child: SizedBox(width: width, child: card),
      );
    }
    const estimate = 260.0;
    final left = (hole.center.dx - width / 2).clamp(
      margin,
      size.width - width - margin,
    );
    if (size.height - hole.bottom > estimate + margin) {
      return Positioned(
        left: left,
        top: hole.bottom + 12,
        width: width,
        child: card,
      );
    }
    if (hole.top > estimate + margin) {
      return Positioned(
        left: left,
        bottom: size.height - hole.top + 12,
        width: width,
        child: card,
      );
    }
    if (size.width - hole.right > width + margin * 2) {
      return Positioned(
        left: hole.right + 12,
        top: margin,
        bottom: margin,
        width: width,
        child: Align(alignment: Alignment.centerLeft, child: card),
      );
    }
    if (hole.left > width + margin * 2) {
      return Positioned(
        left: hole.left - width - 12,
        top: margin,
        bottom: margin,
        width: width,
        child: Align(alignment: Alignment.centerRight, child: card),
      );
    }
    // El elemento ocupa casi toda la pantalla: la tarjeta abajo, encima.
    return Positioned(
      left: left,
      bottom: margin,
      width: width,
      child: card,
    );
  }
}

class _ScrimPainter extends CustomPainter {
  _ScrimPainter({required this.hole, required this.ring});

  final Rect? hole;
  final Color ring;

  @override
  void paint(Canvas canvas, Size size) {
    final scrim = Paint()..color = const Color(0xB3061A24);
    final screen = Path()..addRect(Offset.zero & size);
    final rect = hole;
    if (rect == null) {
      canvas.drawPath(screen, scrim);
      return;
    }
    final rounded = RRect.fromRectAndRadius(rect, const Radius.circular(14));
    canvas.drawPath(
      Path.combine(PathOperation.difference, screen, Path()..addRRect(rounded)),
      scrim,
    );
    canvas
      ..drawRRect(
        rounded,
        Paint()
          ..color = ring.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8,
      )
      ..drawRRect(
        rounded,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_ScrimPainter old) => old.hole != hole || old.ring != ring;
}

class _TourCard extends StatelessWidget {
  const _TourCard({
    super.key,
    required this.stop,
    required this.index,
    required this.total,
    required this.name,
    required this.busy,
    required this.onNext,
    required this.onExit,
    this.onBack,
  });

  final TourStop stop;
  final int index;
  final int total;
  final String name;
  final bool busy;
  final VoidCallback onNext;
  final VoidCallback onExit;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    final last = index == total - 1;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - t)),
          child: child,
        ),
      ),
      child: Material(
        color: theme.colorScheme.surface,
        elevation: 12,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    '$name · ${index + 1} de $total',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Salir del recorrido (Esc)',
                    visualDensity: VisualDensity.compact,
                    onPressed: onExit,
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ],
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (index + 1) / total,
                  minHeight: 4,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (stop.icon != null) ...[
                    Icon(stop.icon, color: theme.colorScheme.primary),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(stop.title, style: theme.textTheme.titleMedium),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.45,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(stop.body, style: const TextStyle(height: 1.4)),
                      for (final bullet in stop.bullets)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('•  '),
                              Expanded(
                                child: Text(
                                  bullet,
                                  style: const TextStyle(height: 1.35),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (index == 0)
                    Text(
                      '← → para moverte · Esc para salir',
                      style: TextStyle(fontSize: 11.5, color: muted),
                    ),
                  const Spacer(),
                  if (onBack != null)
                    TextButton(
                      onPressed: onBack,
                      child: const Text('Anterior'),
                    ),
                  const SizedBox(width: 6),
                  FilledButton(
                    onPressed: busy ? null : onNext,
                    child: Text(last ? 'Terminar' : 'Siguiente'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
