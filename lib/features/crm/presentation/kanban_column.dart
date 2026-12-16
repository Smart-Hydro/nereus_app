import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/tokens.dart';

/// Columna de un tablero: encabezado, tarjetas y destino de arrastre.
///
/// Con [scrollable] la columna usa el alto disponible y las tarjetas se
/// desplazan dentro; sin él crece con su contenido (vista apilada en móvil).
class KanbanColumn<T extends Object> extends StatelessWidget {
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
    this.icon,
    this.scrollable = false,
  });

  final String title;
  final Color color;
  final String summary;
  final String emptyText;
  final List<Widget> children;
  final bool Function(T data) canAccept;
  final ValueChanged<T> onAccept;
  final String? trailing;
  final bool scrollable;

  /// Ícono opcional del encabezado; sin él se muestra un punto de color.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final surface2 = dark ? NereusTokens.darkRaised : NereusTokens.surface2;
    final line = dark ? NereusTokens.darkLine : NereusTokens.line;
    final muted = dark ? NereusTokens.darkMuted : NereusTokens.inkMuted;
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
      onWillAcceptWithDetails: (details) => canAccept(details.data),
      onAcceptWithDetails: (details) => onAccept(details.data),
      builder: (context, candidateData, _) {
        final hovering = candidateData.isNotEmpty;
        return AnimatedContainer(
          duration: NereusTokens.fast,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: hovering
                ? color.withValues(alpha: 0.1)
                : surface2.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(NereusTokens.radiusLg),
            border: Border.all(
              color: hovering ? color : line,
              width: hovering ? 1.6 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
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
                  if (trailing != null)
                    Text(
                      trailing!,
                      style: TextStyle(fontSize: 11.5, color: muted),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(summary, style: TextStyle(fontSize: 11.5, color: muted)),
              const SizedBox(height: 10),
              if (scrollable)
                Expanded(
                  child: ListView(padding: EdgeInsets.zero, children: cards),
                )
              else
                ...cards,
            ],
          ),
        );
      },
    );
  }
}
