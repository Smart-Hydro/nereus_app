import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/deal_tasks.dart';
import 'package:nereus_app/features/crm/domain/pipeline_indicators.dart';

/// Resumen gráfico de la oportunidad: avance de tareas y probabilidad en
/// anillos, y lo que importa de un vistazo (valor, cierre, vencidas,
/// cotizaciones).
class DealProgressHero extends StatelessWidget {
  const DealProgressHero({
    super.key,
    required this.deal,
    required this.tasks,
    required this.quotes,
  });

  final OpportunityItem deal;
  final List<FollowUpItem> tasks;
  final List<KildeQuote> quotes;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final progress = TaskProgress.of(tasks, now);
    final accepted = quotes.where((q) => q.status == 'accepted').length;
    final close = _closeLabel(deal, now);
    final red = NereusTokens.status(context, NereusTokens.danger);
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Wrap(
        spacing: 28,
        runSpacing: 16,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _Ring(
            fraction: progress.fraction,
            label: 'Avance de tareas',
            center: progress.total == 0
                ? '—'
                : '${(progress.fraction * 100).round()}%',
            caption: progress.total == 0
                ? 'Sin tareas'
                : '${progress.done} de ${progress.total}',
            color: NereusTokens.emerald,
          ),
          _Ring(
            fraction: (deal.probability / 100).clamp(0.0, 1.0),
            label: 'Probabilidad de cierre',
            center: '${deal.probability.round()}%',
            caption: clp(deal.weightedValue),
            color: NereusTokens.hydroBlue,
          ),
          _Stat(
            icon: LucideIcons.circleDollarSign,
            label: 'Valor',
            value: deal.estimatedValue > 0 ? clp(deal.estimatedValue) : '—',
            color: NereusTokens.navy,
          ),
          if (close != null)
            _Stat(
              icon: LucideIcons.calendarClock,
              label: 'Cierre estimado',
              value: close.$1,
              note: close.$2,
              color: close.$3 ? red : NereusTokens.amber,
            ),
          _Stat(
            icon: LucideIcons.triangleAlert,
            label: 'Tareas vencidas',
            value: '${progress.overdue}',
            color: progress.overdue > 0 ? red : NereusTokens.emerald,
          ),
          _Stat(
            icon: LucideIcons.fileText,
            label: 'Cotizaciones',
            value: '${quotes.length}',
            note: quotes.isEmpty
                ? null
                : '$accepted aceptada${accepted == 1 ? '' : 's'}',
            color: NereusTokens.lagoon,
          ),
        ],
      ),
    );
  }

  /// (fecha, nota, atrasado) del cierre estimado.
  (String, String, bool)? _closeLabel(OpportunityItem deal, DateTime now) {
    final raw = deal.expectedCloseDate;
    if (raw == null || raw.isEmpty) return null;
    final date = DateTime.tryParse(raw);
    if (date == null) return null;
    final days = DateTime(
      date.year,
      date.month,
      date.day,
    ).difference(DateTime(now.year, now.month, now.day)).inDays;
    final late = days < 0 && !(deal.isWon || deal.isLost);
    return (
      NereusFormat.date(raw),
      late
          ? 'atrasado ${-days} d'
          : days == 0
          ? 'hoy'
          : days > 0
          ? 'en $days d'
          : '',
      late,
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({
    required this.fraction,
    required this.label,
    required this.center,
    required this.caption,
    required this.color,
  });

  final double fraction;
  final String label;
  final String center;
  final String caption;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final muted = NereusTokens.text(context).withValues(alpha: 0.65);
    final tone = NereusTokens.readable(context, color);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 76,
          height: 76,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: fraction,
                  strokeWidth: 8,
                  strokeCap: StrokeCap.round,
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.15),
                ),
              ),
              Text(
                center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: tone,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label.toUpperCase(),
              style: TextStyle(
                fontSize: 10.5,
                letterSpacing: 0.7,
                fontWeight: FontWeight.w600,
                color: muted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              caption,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.note,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? note;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final muted = NereusTokens.text(context).withValues(alpha: 0.65);
    final tone = NereusTokens.readable(context, color);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 19, color: tone),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label.toUpperCase(),
              style: TextStyle(
                fontSize: 10.5,
                letterSpacing: 0.7,
                fontWeight: FontWeight.w600,
                color: muted,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (note != null && note!.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Text(note!, style: TextStyle(fontSize: 12, color: tone)),
                ],
              ],
            ),
          ],
        ),
      ],
    );
  }
}
