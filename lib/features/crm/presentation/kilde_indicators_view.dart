import 'package:flutter/material.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/theme/kilde_icons.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';

/// Cuerpo de Indicadores: cifras clave arriba, prospectos y cotizaciones como
/// barras de proporción, y lo que pide atención al final.
class KildeIndicatorsBody extends StatelessWidget {
  const KildeIndicatorsBody({super.key, required this.data});

  final KildeIndicators data;

  @override
  Widget build(BuildContext context) {
    final answered =
        data.quotesAccepted + data.quotesObjected + data.quotesRejected;
    final acceptance = answered == 0
        ? null
        : (data.quotesAccepted * 100 / answered).round();
    final prospects = _Breakdown(
      title: 'Prospectos',
      icon: KildeIcons.contacted,
      caption:
          '${data.contacted} contactados de ${data.contacted + data.notContacted}',
      segments: [
        _Segment(
          'Con requerimiento',
          data.withRequirement,
          NereusTokens.hydroBlue,
        ),
        _Segment(
          'Sin requerimiento',
          data.withoutRequirement,
          NereusTokens.amber,
        ),
        _Segment('No contactados', data.notContacted, NereusTokens.slateMuted),
      ],
    );
    final quotes = _Breakdown(
      title: 'Cotizaciones',
      icon: KildeIcons.quote,
      caption: answered == 0
          ? 'Sin respuestas aún'
          : '$answered con respuesta · ${data.quotesWithoutResponse} sin responder',
      segments: [
        _Segment('Aceptadas', data.quotesAccepted, NereusTokens.emerald),
        _Segment('Objetadas', data.quotesObjected, NereusTokens.amber),
        _Segment('Rechazadas', data.quotesRejected, NereusTokens.danger),
        _Segment(
          'Sin respuesta',
          data.quotesWithoutResponse,
          NereusTokens.slateMuted,
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth - 32 >= 900;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            if (data.periodLabel != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _PeriodChip(label: data.periodLabel!),
                ),
              ),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _Hero(
                  width: _heroWidth(box.maxWidth - 32),
                  icon: KildeIcons.purchaseOrder,
                  label: 'Venta neta',
                  value: clp(data.salesNet),
                  hint:
                      '${data.salesCount} ${data.salesCount == 1 ? 'venta' : 'ventas'} con OC',
                  color: NereusTokens.emerald,
                ),
                _Hero(
                  width: _heroWidth(box.maxWidth - 32),
                  icon: KildeIcons.discount,
                  label: 'Embudo ponderado',
                  value: clp(data.weighted),
                  hint: 'Según probabilidad de cada etapa',
                  color: NereusTokens.hydroBlue,
                ),
                _Hero(
                  width: _heroWidth(box.maxWidth - 32),
                  icon: KildeIcons.answered,
                  label: 'Aceptación',
                  value: acceptance == null ? '—' : '$acceptance%',
                  hint: 'Aceptadas sobre cotizaciones con respuesta',
                  color: NereusTokens.lagoon,
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: prospects),
                  const SizedBox(width: 12),
                  Expanded(child: quotes),
                ],
              )
            else ...[
              prospects,
              const SizedBox(height: 12),
              quotes,
            ],
            const SizedBox(height: 16),
            _Attention(data: data),
          ],
        );
      },
    );
  }

  static double _heroWidth(double max) {
    if (max >= 900) return ((max - 24) / 3).floorToDouble();
    if (max >= 560) return ((max - 12) / 2).floorToDouble();
    return max;
  }
}

class _PeriodChip extends StatelessWidget {
  const _PeriodChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final color = NereusTokens.status(context, NereusTokens.hydroBlue);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(KildeIcons.calendar, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            'Período $label',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

Widget _surface(BuildContext context, {required Widget child, Color? accent}) {
  return Container(
    decoration: BoxDecoration(
      color: NereusTokens.panel(context),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
        color:
            accent?.withValues(alpha: 0.45) ?? NereusTokens.hairline(context),
      ),
    ),
    child: child,
  );
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.width,
    required this.icon,
    required this.label,
    required this.value,
    required this.hint,
    required this.color,
  });

  final double width;
  final IconData icon;
  final String label;
  final String value;
  final String hint;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tone = NereusTokens.status(context, color);
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    return SizedBox(
      width: width,
      child: _surface(
        context,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: tone),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        value,
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: NereusTokens.text(context),
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(hint, style: TextStyle(fontSize: 12, color: muted)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Segment {
  const _Segment(this.label, this.count, this.color);

  final String label;
  final int count;
  final Color color;
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({
    required this.title,
    required this.icon,
    required this.caption,
    required this.segments,
  });

  final String title;
  final IconData icon;
  final String caption;
  final List<_Segment> segments;

  @override
  Widget build(BuildContext context) {
    final total = segments.fold<int>(0, (sum, s) => sum + s.count);
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    return _surface(
      context,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: NereusTokens.text(context)),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(caption, style: TextStyle(fontSize: 12.5, color: muted)),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 12,
                child: total == 0
                    ? ColoredBox(
                        color: NereusTokens.hairline(context),
                        child: const SizedBox.expand(),
                      )
                    : Row(
                        children: [
                          for (final s in segments)
                            if (s.count > 0)
                              Expanded(
                                flex: s.count,
                                child: ColoredBox(
                                  color: NereusTokens.status(context, s.color),
                                  child: const SizedBox.expand(),
                                ),
                              ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 12),
            for (final s in segments)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: NereusTokens.status(context, s.color),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.label,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                    Text(
                      total == 0 ? '' : '${(s.count * 100 / total).round()}%  ',
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                    Text(
                      '${s.count}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Attention extends StatelessWidget {
  const _Attention({required this.data});

  final KildeIndicators data;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    final items = [
      (
        KildeIcons.alert,
        'Sin próxima acción',
        data.missingNext,
        NereusTokens.amber,
      ),
      (
        KildeIcons.overdue,
        'Actividades atrasadas',
        data.overdue,
        NereusTokens.danger,
      ),
      (
        KildeIcons.received,
        'Consultas pendientes',
        data.openRfis,
        NereusTokens.hydroBlue,
      ),
    ];
    final pending = items.fold<int>(0, (s, i) => s + i.$3);
    return _surface(
      context,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Requiere atención',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 2),
            Text(
              pending == 0
                  ? 'Todo al día.'
                  : 'Lo que conviene resolver primero.',
              style: TextStyle(fontSize: 12.5, color: muted),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final item in items)
                  _AttentionTile(
                    icon: item.$1,
                    label: item.$2,
                    count: item.$3,
                    color: item.$4,
                  ),
              ],
            ),
            if (data.openRfiPeople.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Consultas pendientes por persona',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: muted,
                ),
              ),
              const SizedBox(height: 6),
              for (final person in data.openRfiPeople)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 13,
                        backgroundColor: NereusTokens.hydroBlue.withValues(
                          alpha: 0.18,
                        ),
                        child: Text(
                          '${person.count}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          [
                            person.name,
                            if ((person.since ?? '').isNotEmpty)
                              'desde ${formatKildeStamp(person.since!)}',
                            if (person.opportunities.isNotEmpty)
                              person.opportunities.join(', '),
                          ].join(' · '),
                          style: const TextStyle(fontSize: 13.5),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AttentionTile extends StatelessWidget {
  const _AttentionTile({
    required this.icon,
    required this.label,
    required this.count,
    required this.color,
  });

  final IconData icon;
  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final active = count > 0;
    final tone = active
        ? NereusTokens.status(context, color)
        : NereusTokens.status(context, NereusTokens.emerald);
    return Container(
      constraints: const BoxConstraints(minWidth: 200),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            active ? icon : Icons.check_circle_outline,
            size: 18,
            color: tone,
          ),
          const SizedBox(width: 10),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: tone,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(label, style: const TextStyle(fontSize: 13.5)),
          ),
        ],
      ),
    );
  }
}
