import 'package:flutter/material.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/chart_motion.dart';
import 'package:nereus_app/features/crm/domain/lead_indicators.dart';
import 'package:nereus_app/features/crm/presentation/kpi_widgets.dart';

/// Embudo horizontal animado: cada etapa se mide contra los prospectos.
class FunnelBars extends StatelessWidget {
  const FunnelBars({
    super.key,
    required this.stages,
    required this.onTap,
    this.active,
    this.animate = true,
  });

  final List<IndicatorStage> stages;
  final ValueChanged<IndicatorStage> onTap;
  final IndicatorFilter? active;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final top = stages.isEmpty ? 0 : stages.first.count;
    if (top == 0) {
      return Text(
        'Sin prospectos en el rango.',
        style: TextStyle(color: inkOf(context)),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < stages.length; i++)
          _stageRow(context, stages[i], top, i),
      ],
    );
  }

  Widget _stageRow(
    BuildContext context,
    IndicatorStage stage,
    int top,
    int index,
  ) {
    final fraction = stage.count / top;
    final pct = (fraction * 100).round();
    final selected =
        active != null &&
        active!.dim == IndicatorDim.funnel &&
        active!.key == stage.key;
    final track = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkLine
        : NereusTokens.surface2;
    return Tooltip(
      message: '${stage.label}: ${stage.count} ($pct% de prospectos)',
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => onTap(stage),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              SizedBox(
                width: 132,
                child: Text(
                  stage.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : null,
                  ),
                ),
              ),
              Expanded(
                child: Container(
                  height: 22,
                  decoration: BoxDecoration(
                    color: track,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: ChartReveal(
                    index: index,
                    animate: animate,
                    builder: (context, t) => Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: (fraction * t).clamp(0.0, 1.0),
                        child: Container(
                          decoration: waterFill(
                            from: selected
                                ? NereusTokens.navy
                                : NereusTokens.hydroBlue,
                            to: selected
                                ? NereusTokens.hydroBlue
                                : NereusTokens.mint,
                          ),
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 6),
                          // Con 0 la barra no tiene ancho: el número ya está
                          // en el porcentaje de la derecha.
                          child: stage.count == 0
                              ? null
                              : Text(
                                  '${stage.count}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  '$pct%',
                  textAlign: TextAlign.end,
                  style: TextStyle(fontSize: 12, color: inkOf(context)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Evolución semanal: nuevos y contactados por semana. Tocar una semana abre
/// los prospectos creados en ella.
class WeeklyColumns extends StatelessWidget {
  const WeeklyColumns({
    super.key,
    required this.weeks,
    required this.onWeek,
    this.animate = true,
  });

  final List<IndicatorWeek> weeks;
  final ValueChanged<IndicatorWeek> onWeek;
  final bool animate;

  static const _chartHeight = 110.0;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    var max = 1;
    for (final w in weeks) {
      if (w.created > max) max = w.created;
      if (w.contacted > max) max = w.contacted;
    }
    final hasData = weeks.any((w) => w.created > 0 || w.contacted > 0);
    if (!hasData) {
      return Text(
        'Sin actividad en las últimas semanas.',
        style: TextStyle(color: muted),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          children: [
            _legend(NereusTokens.hydroBlue, 'Nuevos', muted),
            _legend(NereusTokens.emerald, 'Contactados', muted),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: _chartHeight + 44,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (wi, week) in weeks.indexed)
                Expanded(
                  child: Tooltip(
                    message:
                        'Semana del ${NereusFormat.dateOf(week.start)}: '
                        '${week.created} nuevos, ${week.contacted} contactados',
                    child: InkWell(
                      onTap: () => onWeek(week),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _column(
                                week.created / max,
                                NereusTokens.hydroBlue,
                                NereusTokens.mint,
                                wi,
                              ),
                              const SizedBox(width: 2),
                              _column(
                                week.contacted / max,
                                NereusTokens.emerald,
                                NereusTokens.hydroOlive,
                                wi,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            NereusFormat.dateOf(week.start).substring(0, 5),
                            style: TextStyle(fontSize: 10, color: muted),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _column(double fraction, Color base, Color top, int index) {
    return ChartReveal(
      index: index,
      animate: animate,
      builder: (context, t) {
        final value = fraction * t;
        return Container(
          width: 9,
          height: value <= 0 ? 0 : 3 + value * (_chartHeight - 3),
          decoration: waterFill(from: base, to: top, radius: 3, vertical: true),
        );
      },
    );
  }

  Widget _legend(Color color, String label, Color muted) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(width: 9, height: 9, color: color),
      const SizedBox(width: 4),
      Text(label, style: TextStyle(fontSize: 11, color: muted)),
    ],
  );
}
