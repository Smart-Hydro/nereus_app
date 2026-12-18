import 'package:flutter/material.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/chart_motion.dart';
import 'package:nereus_app/features/crm/domain/lead_indicators.dart';
import 'package:nereus_app/features/crm/presentation/kpi_widgets.dart';

/// Tarjeta de un indicador: título, nota opcional y contenido.
class IndicatorCard extends StatelessWidget {
  const IndicatorCard({
    super.key,
    required this.title,
    required this.child,
    this.note,
    this.help,
  });

  final String title;
  final String? note;

  /// Qué mide y cómo se calcula; se ve al tocar el icono de ayuda.
  final String? help;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    final line =
        (Theme.of(context).brightness == Brightness.dark
                ? NereusTokens.darkLine
                : NereusTokens.line)
            .withValues(alpha: 0.6);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            if (help != null)
              Tooltip(
                message: help,
                triggerMode: TooltipTriggerMode.tap,
                showDuration: const Duration(seconds: 6),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: muted,
                  ),
                ),
              ),
          ],
        ),
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(note!, style: TextStyle(fontSize: 11, color: muted)),
          ),
        const SizedBox(height: 8),
        Divider(height: 1, thickness: 1, color: line),
        const SizedBox(height: 12),
        child,
      ],
    );
  }
}

/// Rejilla responsive: 3 columnas en escritorio amplio, 2 en intermedio y 1 en móvil.
class IndicatorGrid extends StatelessWidget {
  const IndicatorGrid({super.key, required this.children});

  final List<Widget> children;

  static int columnsFor(double width) =>
      width >= 1100 ? 3 : (width >= 700 ? 2 : 1);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 12.0;
        final cols = columnsFor(box.maxWidth);
        final width = (box.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

/// Barras horizontales por grupo. Tocar una barra la selecciona y abre su panel.
/// Si hay más de [maxRows] grupos, el resto se resume en "Otros" (no tocable).
class IndicatorBarList extends StatelessWidget {
  const IndicatorBarList({
    super.key,
    required this.bars,
    required this.onTap,
    this.active,
    this.animate = true,
    this.maxRows = 7,
    this.emptyText = 'Sin datos en este rango.',
  });

  final List<IndicatorBar> bars;
  final ValueChanged<IndicatorBar> onTap;
  final IndicatorFilter? active;
  final bool animate;
  final int maxRows;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final total = bars.fold<int>(0, (sum, b) => sum + b.count);
    if (total == 0) {
      return Text(emptyText, style: TextStyle(color: inkOf(context)));
    }
    final rows = <Widget>[];
    if (bars.length > maxRows) {
      final head = bars.take(maxRows - 1).toList();
      final rest = bars.skip(maxRows - 1).toList();
      final restCount = rest.fold<int>(0, (sum, b) => sum + b.count);
      for (final bar in head) {
        rows.add(_row(context, bar, rows.length));
      }
      rows.add(
        _row(
          context,
          IndicatorBar(
            dim: rest.first.dim,
            key: '__others__',
            label: 'Otros (${rest.length})',
            count: restCount,
            total: total,
          ),
          rows.length,
          tappable: false,
        ),
      );
    } else {
      for (final bar in bars) {
        rows.add(_row(context, bar, rows.length));
      }
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: rows,
    );
  }

  Widget _row(
    BuildContext context,
    IndicatorBar bar,
    int index, {
    bool tappable = true,
  }) {
    final muted = inkOf(context);
    final selected = active != null && active!.sameAs(bar.filter);
    final color = selected ? NereusTokens.hydroBlue : muted;
    return Tooltip(
      message: '${bar.label}: ${bar.count} (${bar.percent}%)',
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: tappable ? () => onTap(bar) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      bar.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: selected ? FontWeight.w700 : null,
                      ),
                    ),
                  ),
                  Text(
                    '${bar.count} · ${bar.percent}%',
                    style: TextStyle(fontSize: 12, color: color),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              ChartReveal(
                index: index,
                animate: animate,
                builder: (context, t) => ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: SizedBox(
                    height: 8,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: ColoredBox(
                            color:
                                Theme.of(context).brightness == Brightness.dark
                                ? NereusTokens.darkLine
                                : NereusTokens.surface2,
                          ),
                        ),
                        FractionallySizedBox(
                          widthFactor: (bar.fraction * t).clamp(0.0, 1.0),
                          child: DecoratedBox(
                            decoration: waterFill(
                              from: selected
                                  ? NereusTokens.navy
                                  : NereusTokens.hydroBlue,
                              to: selected
                                  ? NereusTokens.hydroBlue
                                  : NereusTokens.mint,
                              radius: 4,
                            ),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
