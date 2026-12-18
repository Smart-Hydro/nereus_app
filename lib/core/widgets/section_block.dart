import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/tokens.dart';

/// Sección plana: título, línea inferior y contenido, sin borde ni sombra.
/// Sustituye a las cards para agrupar contenido que no se arrastra ni se abre.
class SectionBlock extends StatelessWidget {
  const SectionBlock({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.padding = const EdgeInsets.only(top: NereusTokens.spaceMd),
  });

  final String title;
  final Widget child;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final line = (dark ? NereusTokens.darkLine : NereusTokens.line).withValues(
      alpha: 0.6,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
        const SizedBox(height: NereusTokens.spaceSm),
        Divider(height: 1, thickness: 1, color: line),
        Padding(padding: padding, child: child),
      ],
    );
  }
}

/// Panel plano: solo espacio interior y una línea inferior sutil. Misma firma
/// que `GlassCard` (sin `onTap`) para migrar sin tocar el contenido.
class FlatPanel extends StatelessWidget {
  const FlatPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(NereusTokens.spaceMd),
    this.divider = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final line = (dark ? NereusTokens.darkLine : NereusTokens.line).withValues(
      alpha: 0.6,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: divider ? Border(bottom: BorderSide(color: line)) : null,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}
