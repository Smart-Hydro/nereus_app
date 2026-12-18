import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/motion.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/chart_motion.dart';
import 'package:nereus_app/features/crm/domain/lead_funnel.dart';

/// Lenguaje visual compartido de indicadores: trazos finos, sin cajas,
/// color solo para lo que requiere atención.
Color inkOf(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? NereusTokens.darkMuted
    : NereusTokens.inkMuted;

/// Anillo fino con porcentaje (0-100). Sin dato: trazo vacío y guion.
class KpiRing extends StatelessWidget {
  const KpiRing({
    super.key,
    required this.percent,
    required this.label,
    this.caption,
    this.size = 92,
    this.onTap,
  });

  final double? percent;
  final String label;
  final String? caption;
  final double size;

  /// Si se entrega, el indicador se puede tocar para ver los prospectos que
  /// lo componen.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    final value = percent;
    return _Tappable(
      onTap: value == null ? null : onTap,
      child: Semantics(
        label: '$label: ${value == null ? 'sin dato' : '${value.round()} %'}',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: size,
              height: size,
              child: TweenAnimationBuilder<double>(
                tween: Tween(
                  begin: 0,
                  end: value == null ? 0 : (value / 100).clamp(0, 1),
                ),
                duration: Motion.of(context, Motion.slow),
                curve: Curves.easeOutCubic,
                builder: (context, fraction, child) => CustomPaint(
                  painter: _RingPainter(
                    fraction: fraction,
                    track: Theme.of(context).brightness == Brightness.dark
                        ? NereusTokens.darkLine
                        : NereusTokens.line,
                    color: NereusTokens.hydroBlue,
                  ),
                  child: child,
                ),
                child: Center(
                  child: value == null
                      ? Text(
                          '—',
                          style: Theme.of(context).textTheme.titleMedium,
                        )
                      : CountUp(
                          value: value,
                          suffix: ' %',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(label, style: const TextStyle(fontSize: 13)),
            if (caption != null)
              Text(caption!, style: TextStyle(fontSize: 11.5, color: muted)),
          ],
        ),
      ),
    );
  }
}

/// Zona tocable de un indicador: realce al pasar el puntero y una pista
/// "Ver detalle" al pie. Sin [onTap] se dibuja el contenido tal cual.
class _Tappable extends StatelessWidget {
  const _Tappable({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (onTap == null) return child;
    final hint = NereusTokens.readable(context, NereusTokens.hydroBlue);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            child,
            const SizedBox(height: 4),
            Text(
              'Ver detalle ›',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: hint,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.fraction,
    required this.track,
    required this.color,
  });

  final double fraction;
  final Color track;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 4.0;
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawArc(arc, 0, math.pi * 2, false, base);
    if (fraction > 0) {
      final progress = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke
        ..color = color;
      canvas.drawArc(
        arc,
        -math.pi / 2,
        math.pi * 2 * fraction,
        false,
        progress,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.track != track || old.color != color;
}

/// Barra delgada de proporción (0-1).
class ThinBar extends StatelessWidget {
  const ThinBar({super.key, required this.fraction, this.color});

  final double fraction;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final track = dark ? NereusTokens.darkLine : NereusTokens.line;
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: SizedBox(
        height: 4,
        child: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: track)),
            FractionallySizedBox(
              widthFactor: fraction.clamp(0, 1).toDouble(),
              child: ColoredBox(color: color ?? NereusTokens.hydroBlue),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cifra grande con etiqueta y una frase corta de ayuda. Sin caja.
class KpiFigure extends StatelessWidget {
  const KpiFigure({
    super.key,
    required this.value,
    required this.label,
    required this.help,
    this.alert = false,
    this.onTap,
  });

  final String value;
  final String label;
  final String help;
  final bool alert;

  /// Si se entrega, se puede tocar para ver los prospectos que lo componen.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    final red = NereusTokens.readable(context, NereusTokens.danger);
    return _Tappable(
      onTap: onTap,
      child: Semantics(
        label: '$label: $value. $help',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Builder(
              builder: (context) {
                final style = Theme.of(
                  context,
                ).textTheme.headlineSmall?.copyWith(color: alert ? red : null);
                final n = int.tryParse(value);
                return n == null
                    ? Text(value, style: style)
                    : CountUp(value: n, style: style);
              },
            ),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 2),
            Text(help, style: TextStyle(fontSize: 11.5, color: muted)),
          ],
        ),
      ),
    );
  }
}

/// Embudo de barras horizontales. Tocar una etapa llama [onStage] con su filtro.
class FunnelChart extends StatelessWidget {
  const FunnelChart({super.key, required this.funnel, this.onStage});

  final LeadFunnel funnel;
  final ValueChanged<String>? onStage;

  @override
  Widget build(BuildContext context) {
    final stages = funnelStages(funnel);
    final top = (stages.first.count ?? 0).clamp(1, 1 << 30);
    final muted = inkOf(context);
    final rows = <Widget>[];
    int? previous;
    for (final stage in stages) {
      final count = stage.count;
      final advance = (count != null && previous != null && previous > 0)
          ? '${(count * 100 / previous).round()} % del anterior'
          : null;
      rows.add(
        _FunnelRow(
          label: stage.label,
          count: count,
          fraction: count == null ? 0 : count / top,
          caption: advance,
          onTap: stage.filterKey == null || onStage == null || count == null
              ? null
              : () => onStage!(stage.filterKey!),
        ),
      );
      previous = count ?? previous;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...rows,
        const SizedBox(height: 10),
        Text(
          'Perdidos: ${funnel.lost ?? '—'}',
          style: TextStyle(fontSize: 12, color: muted),
        ),
      ],
    );
  }
}

class _FunnelRow extends StatelessWidget {
  const _FunnelRow({
    required this.label,
    required this.count,
    required this.fraction,
    this.caption,
    this.onTap,
  });

  final String label;
  final int? count;
  final double fraction;
  final String? caption;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(label, style: const TextStyle(fontSize: 13)),
                ),
                if (caption != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Text(
                      caption!,
                      style: TextStyle(fontSize: 11.5, color: muted),
                    ),
                  ),
                Text(
                  count?.toString() ?? '—',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
            ),
            const SizedBox(height: 6),
            ThinBar(fraction: fraction),
          ],
        ),
      ),
    );
  }
}
