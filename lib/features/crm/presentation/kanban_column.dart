import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/motion.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/water_effects.dart';

/// Columna de un tablero: encabezado, tarjetas y destino de arrastre.
///
/// Con [scrollable] la columna usa el alto disponible y las tarjetas se
/// desplazan dentro; sin él crece con su contenido (vista apilada en móvil).
class KanbanColumn<T extends Object> extends StatefulWidget {
  const KanbanColumn({
    super.key,
    required this.title,
    required this.color,
    required this.summary,
    required this.emptyText,
    required this.children,
    required this.canAccept,
    required this.onAccept,
    this.trailing,
    this.headerBuilder,
    this.icon,
    this.indicators,
    this.inlineIndicators = false,
    this.scrollable = false,
    this.panel = false,
    this.share,
  });

  /// Estilo panel: fondo teñido con el color de la etapa, encabezado con
  /// píldora de probabilidad y barra de peso dentro del total.
  final bool panel;

  /// Fracción (0–1) del valor total que concentra la columna; solo en [panel].
  final double? share;

  final String title;
  final Color color;
  final String summary;
  final String emptyText;
  final List<Widget> children;
  final bool Function(T data) canAccept;
  final ValueChanged<T> onAccept;
  final String? trailing;
  final Widget Function(Widget header)? headerBuilder;
  final bool scrollable;

  /// Ícono opcional del encabezado; sin él se muestra un punto de color.
  final IconData? icon;

  /// Indicadores opcionales bajo el resumen (chips de alerta, avance).
  final Widget? indicators;

  /// Muestra el resumen como badge y las alertas en la misma fila.
  final bool inlineIndicators;

  @override
  State<KanbanColumn<T>> createState() => _KanbanColumnState<T>();
}

class _KanbanColumnState<T extends Object> extends State<KanbanColumn<T>> {
  final _ripple = GlobalKey<WaterRippleState>();
  var _bump = 0;

  void _dropped(DragTargetDetails<T> details) {
    final box = context.findRenderObject();
    if (box is RenderBox && Motion.effectsEnabled(context)) {
      // Punto de soltado: el centro del arrastre, en coordenadas de la columna.
      _ripple.currentState?.splash(box.globalToLocal(details.offset));
      setState(() => _bump++);
    }
    widget.onAccept(details.data);
  }

  /// Una sola línea: contador y alertas como badges con icono.
  Widget _summaryRow(
    BuildContext context,
    String summary,
    Color color,
    Color muted,
  ) {
    final base = NereusTokens.badgeInk(context, color);
    final tint = color;
    return SizedBox(
      width: double.infinity,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.people_alt_outlined, size: 12, color: base),
                  const SizedBox(width: 5),
                  Text(
                    summary,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: base,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.indicators != null) ...[
              const SizedBox(width: 6),
              widget.indicators!,
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title;
    final color = widget.color;
    final summary = widget.summary;
    final emptyText = widget.emptyText;
    final children = widget.children;
    final scrollable = widget.scrollable;
    final icon = widget.icon;
    final trailing = widget.trailing;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? NereusTokens.darkMuted : NereusTokens.inkMuted;
    final header = Row(
      children: [
        if (icon != null)
          Icon(icon, size: 16, color: color)
        else
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        if (trailing != null && widget.panel)
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 2,
            ),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              trailing,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: NereusTokens.readable(context, color),
              ),
            ),
          )
        else if (trailing != null)
          Text(
            trailing,
            style: TextStyle(fontSize: 11.5, color: muted),
          ),
      ],
    );
    final cards = [
      if (children.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            emptyText,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: muted),
          ),
        )
      else
        for (final child in children) ...[child, const SizedBox(height: 8)],
    ];

    return DragTarget<T>(
      onWillAcceptWithDetails: (details) => widget.canAccept(details.data),
      onAcceptWithDetails: _dropped,
      builder: (context, candidateData, _) {
        final hovering = candidateData.isNotEmpty;
        return WaterRipple(
          key: _ripple,
          child: AnimatedContainer(
            duration: Motion.of(context, Motion.fast),
            margin: const EdgeInsets.only(bottom: 12),
            padding: widget.panel
                ? const EdgeInsets.fromLTRB(10, 12, 10, 8)
                : const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            decoration: BoxDecoration(
              color: hovering
                  ? color.withValues(alpha: 0.14)
                  : widget.panel
                  ? color.withValues(alpha: dark ? 0.07 : 0.055)
                  : null,
              borderRadius: BorderRadius.circular(NereusTokens.radiusMd),
              border: widget.panel
                  ? Border.all(color: color.withValues(alpha: 0.22))
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                widget.headerBuilder?.call(header) ?? header,
                const SizedBox(height: 2),
                TweenAnimationBuilder<double>(
                  key: ValueKey(_bump),
                  tween: Tween(begin: _bump == 0 ? 1 : 1.18, end: 1),
                  duration: Motion.of(context, Motion.base),
                  curve: Curves.elasticOut,
                  builder: (_, scale, child) => Transform.scale(
                    scale: scale,
                    alignment: Alignment.centerLeft,
                    child: child,
                  ),
                  child: widget.inlineIndicators
                      ? _summaryRow(context, summary, color, muted)
                      : Text(
                          summary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: muted),
                        ),
                ),
                if (widget.indicators != null && !widget.inlineIndicators) ...[
                  const SizedBox(height: 6),
                  widget.indicators!,
                ],
                const SizedBox(height: 8),
                if (widget.panel)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: Stack(
                      children: [
                        Container(
                          height: 4,
                          color: color.withValues(alpha: 0.16),
                        ),
                        FractionallySizedBox(
                          widthFactor: (widget.share ?? 0).clamp(0.04, 1.0),
                          child: Container(height: 4, color: color),
                        ),
                      ],
                    ),
                  )
                else
                  Container(height: 2, color: color.withValues(alpha: 0.7)),
                const SizedBox(height: 10),
                if (scrollable)
                  Expanded(
                    // Margen para que el borde y el realce al pasar el puntero
                    // no queden recortados por el área de desplazamiento, y sin
                    // barra visible: se sigue desplazando con rueda o arrastre.
                    child: ScrollConfiguration(
                      behavior: ScrollConfiguration.of(
                        context,
                      ).copyWith(scrollbars: false),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(2, 4, 2, 8),
                        children: cards,
                      ),
                    ),
                  )
                else
                  ...cards,
              ],
            ),
          ),
        );
      },
    );
  }
}
