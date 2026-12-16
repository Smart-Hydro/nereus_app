part of 'prospectos_screen.dart';

/// Franja de la tarjeta: lo vencido manda; después, la prioridad.
Color _urgencyColor(LeadItem lead) {
  if (leadRequirementOverdue(lead)) return NereusTokens.danger;
  return switch (LeadPriority.normalize(lead.priority)) {
    'URGENT' => NereusTokens.danger,
    'HIGH' => NereusTokens.amber,
    'LOW' => NereusTokens.inkMuted.withValues(alpha: 0.3),
    _ => NereusTokens.hydroBlue.withValues(alpha: 0.55),
  };
}

/// Superficie de la tarjeta: degradado suave del color de la etapa, franja de
/// urgencia y realce al pasar el puntero. Sin desenfoque.
class _LeadCardSurface extends StatefulWidget {
  const _LeadCardSurface({
    super.key,
    required this.child,
    required this.onTap,
    required this.stageColor,
    required this.urgencyColor,
    required this.semanticLabel,
  });

  final Widget child;
  final VoidCallback onTap;
  final Color stageColor;
  final Color urgencyColor;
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
    final animate = !MediaQuery.disableAnimationsOf(context);
    final radius = BorderRadius.circular(NereusTokens.radiusMd);
    final stage = NereusTokens.readable(context, widget.stageColor);
    return Semantics(
      label: widget.semanticLabel,
      container: true,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: AnimatedContainer(
          duration: animate ? NereusTokens.fast : Duration.zero,
          transform: Matrix4.translationValues(
            0,
            _hover && animate ? -2 : 0,
            0,
          ),
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.alphaBlend(stage.withValues(alpha: 0.09), panel),
                panel,
                Color.alphaBlend(stage.withValues(alpha: 0.03), panel),
              ],
              stops: const [0, 0.55, 1],
            ),
            border: Border.all(
              color: _hover ? stage.withValues(alpha: 0.55) : line,
              width: 0.8,
            ),
            boxShadow: _hover
                ? NereusTokens.elevation2
                : NereusTokens.elevation1,
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: 4,
                    child: ColoredBox(
                      color: NereusTokens.readable(
                        context,
                        widget.urgencyColor,
                      ),
                    ),
                  ),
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
      duration: animate ? NereusTokens.fast : Duration.zero,
      builder: (context, t, card) => Transform.rotate(
        angle: animate ? 0.025 * t : 0,
        child: card,
      ),
      child: Material(
        color: Colors.transparent,
        child: SizedBox(width: 240, child: Opacity(opacity: 0.94, child: child)),
      ),
    );
  }
}

/// Iniciales de la empresa (o del contacto si no hay empresa).
class _Initials extends StatelessWidget {
  const _Initials({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ink = NereusTokens.readable(context, color);
    return ExcludeSemantics(
      child: Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: ink.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(NereusTokens.radiusSm),
          border: Border.all(color: ink.withValues(alpha: 0.28)),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: ink,
          ),
        ),
      ),
    );
  }
}
