part of 'prospectos_screen.dart';

/// Superficie de la tarjeta: plana, borde fino que toma el color de la etapa
/// al pasar el puntero. Sin sombra, degradado ni franja lateral.
class _LeadCardSurface extends StatefulWidget {
  const _LeadCardSurface({
    super.key,
    required this.child,
    required this.onTap,
    required this.stageColor,
    required this.semanticLabel,
  });

  final Widget child;
  final VoidCallback onTap;
  final Color stageColor;
  final String semanticLabel;

  @override
  State<_LeadCardSurface> createState() => _LeadCardSurfaceState();
}

class _LeadCardSurfaceState extends State<_LeadCardSurface> {
  var _hover = false;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final panel = dark ? NereusTokens.darkPanel : NereusTokens.surface;
    final line = dark ? NereusTokens.darkLine : NereusTokens.line;
    final animate = Motion.effectsEnabled(context);
    final radius = BorderRadius.circular(NereusTokens.radiusMd);
    final stage = NereusTokens.readable(context, widget.stageColor);
    return Semantics(
      label: widget.semanticLabel,
      container: true,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: AnimatedContainer(
          duration: Motion.of(context, Motion.fast),
          transform: Matrix4.translationValues(
            0,
            _hover && animate ? -2 : 0,
            0,
          ),
          decoration: BoxDecoration(
            borderRadius: radius,
            color: panel,
            border: Border.all(
              color: _hover ? stage.withValues(alpha: 0.55) : line,
              width: 0.8,
            ),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                    child: widget.child,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta "levantada" mientras se arrastra.
class _DragFeedback extends StatelessWidget {
  const _DragFeedback({required this.animate, required this.child});

  final bool animate;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Motion.of(context, Motion.fast),
      builder: (context, t, card) => Transform.rotate(
        angle: animate ? 0.025 * t : 0,
        child: card,
      ),
      child: Material(
        color: Colors.transparent,
        child: SizedBox(
          width: 240,
          child: Opacity(opacity: 0.94, child: child),
        ),
      ),
    );
  }
}
