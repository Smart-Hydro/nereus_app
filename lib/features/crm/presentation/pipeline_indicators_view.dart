import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/theme/kilde_icons.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/pipeline_indicators.dart';
import 'package:nereus_app/features/crm/presentation/deal_group_panel.dart';
import 'package:nereus_app/features/crm/presentation/indicator_charts.dart';
import 'package:nereus_app/features/crm/providers/sector_providers.dart';

/// Pestaña Indicadores del Pipeline: cifras clave, embudo por etapa, barras
/// por grupo y lo que pide atención. Tocar una cifra o barra abre el detalle.
class PipelineIndicatorsView extends ConsumerWidget {
  const PipelineIndicatorsView({
    super.key,
    required this.items,
    required this.stages,
    required this.onOpen,
  });

  final List<OpportunityItem> items;
  final List<OpportunityStageItem> stages;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sectors = ref.watch(sectorsProvider).value ?? const <Sector>[];
    final ind = PipelineIndicators(
      items,
      stages,
      sectorNames: {for (final s in sectors) s.id: s.name},
    );

    void detail(String title, List<OpportunityItem> deals, {String? help}) =>
        showDealGroupPanel(
          context,
          title: title,
          deals: deals,
          definition: help,
          onOpen: onOpen,
        );
    void bar(DealBar b, String prefix) =>
        detail(prefix.isEmpty ? b.label : '$prefix: ${b.label}', b.deals);

    final conversion = ind.conversion;
    final ticket = ind.averageTicket;
    final late = ind.closeLate;
    final overdue = [
      for (final d in ind.open)
        if (dealHealthOf(d, ind.now) == DealHealth.overdue) d,
    ];
    final noAction = [
      for (final d in ind.open)
        if (dealHealthOf(d, ind.now) == DealHealth.noAction) d,
    ];

    return LayoutBuilder(
      builder: (context, box) {
        final inner = box.maxWidth - 32;
        final cols = inner >= 900 ? 3 : (inner >= 560 ? 2 : 1);
        final heroWidth = ((inner - 12 * (cols - 1)) / cols).floorToDouble();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Text('No hay oportunidades en este rango.'),
                ),
              )
            else ...[
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _Hero(
                    width: heroWidth,
                    icon: KildeIcons.deal,
                    label: 'En juego',
                    value: clp(ind.openValue),
                    hint:
                        '${ind.open.length} abiertas'
                        '${ticket > 0 ? ' · ticket medio ${clp(ticket)}' : ''}',
                    color: NereusTokens.navy,
                    onTap: () => detail('En juego', ind.open),
                  ),
                  _Hero(
                    width: heroWidth,
                    icon: KildeIcons.discount,
                    label: 'Ponderado',
                    value: clp(ind.weighted),
                    hint: 'Valor por probabilidad de cada etapa',
                    color: NereusTokens.hydroBlue,
                    onTap: () => detail('Abiertas ponderadas', ind.open),
                  ),
                  _Hero(
                    width: heroWidth,
                    icon: KildeIcons.answered,
                    label: 'Conversión',
                    value: conversion == null ? '—' : '${conversion.round()}%',
                    hint:
                        '${ind.won.length} ganadas · ${ind.lost.length} perdidas'
                        '${ind.won.isEmpty ? '' : ' · ${clp(ind.wonValue)}'}',
                    color: NereusTokens.emerald,
                    onTap: () => detail('Ganadas', ind.won),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _Funnel(
                rows: ind.funnel,
                onTap: (r) => detail(r.stage.name, r.deals),
              ),
              const SizedBox(height: 16),
              _Attention(
                overdue: overdue,
                noAction: noAction,
                closeLate: late,
                onTap: detail,
              ),
              const SizedBox(height: 16),
              IndicatorGrid(
                children: [
                  _barsCard(
                    'Por responsable',
                    ind.byOwner(),
                    (b) => bar(b, 'Responsable'),
                    help: 'Oportunidades abiertas agrupadas por responsable.',
                  ),
                  _barsCard(
                    'Por sector',
                    ind.bySector(),
                    (b) => bar(b, 'Sector'),
                    help: 'Oportunidades abiertas agrupadas por sector.',
                  ),
                  _barsCard(
                    'Por región',
                    ind.byRegion(),
                    (b) => bar(b, 'Región'),
                    help: 'Oportunidades abiertas agrupadas por región.',
                  ),
                  _barsCard(
                    'Antigüedad de abiertas',
                    ind.ageBars(),
                    (b) => bar(b, 'Antigüedad'),
                    help: 'Días desde que se creó cada oportunidad abierta.',
                  ),
                  _barsCard(
                    'Cierres estimados',
                    ind.closingByMonth(),
                    (b) => bar(b, 'Cierre'),
                    help: 'Abiertas según el mes de su cierre estimado (próximos 6).',
                  ),
                  _barsCard(
                    'Motivos de pérdida',
                    ind.lostReasons(),
                    (b) => bar(b, 'Perdidas'),
                    help: 'Oportunidades perdidas agrupadas por motivo.',
                    empty: 'No hay oportunidades perdidas.',
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _barsCard(
    String title,
    List<DealBar> bars,
    ValueChanged<DealBar> onTap, {
    String? help,
    String empty = 'Sin datos en este rango.',
  }) => IndicatorCard(
    title: title,
    help: help,
    child: DealBarList(bars: bars, onTap: onTap, emptyText: empty),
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
    required this.onTap,
  });

  final double width;
  final IconData icon;
  final String label;
  final String value;
  final String hint;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = NereusTokens.status(context, color);
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    return SizedBox(
      width: width,
      child: _Surface(
        onTap: onTap,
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

class _Surface extends StatelessWidget {
  const _Surface({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    return Material(
      color: NereusTokens.panel(context),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: NereusTokens.hairline(context)),
      ),
      child: InkWell(borderRadius: radius, onTap: onTap, child: child),
    );
  }
}

/// Embudo: una fila por etapa con su color, cantidad, valor y ponderado.
class _Funnel extends StatelessWidget {
  const _Funnel({required this.rows, required this.onTap});

  final List<FunnelRow> rows;
  final ValueChanged<FunnelRow> onTap;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    final maxValue = rows.fold<double>(0, (m, r) => r.value > m ? r.value : m);
    final maxCount = rows.fold<int>(0, (m, r) => r.count > m ? r.count : m);
    return _Surface(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(KildeIcons.kanban, size: 18),
                const SizedBox(width: 8),
                Text(
                  'Embudo por etapa',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              'Cuántas oportunidades hay en cada etapa y cuánto valen.',
              style: TextStyle(fontSize: 12.5, color: muted),
            ),
            const SizedBox(height: 12),
            for (final r in rows)
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => onTap(r),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: r.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              r.stage.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14),
                            ),
                          ),
                          Text(
                            '${r.count} · ${clp(r.value)}',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (!r.stage.isClosed && r.count > 0) ...[
                            const SizedBox(width: 8),
                            Text(
                              'pond. ${clp(r.weighted)}',
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: SizedBox(
                          height: 8,
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: ColoredBox(
                                  color: NereusTokens.hairline(context),
                                ),
                              ),
                              Positioned.fill(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: FractionallySizedBox(
                                    widthFactor: maxValue > 0
                                        ? (r.value / maxValue).clamp(0.0, 1.0)
                                        : (maxCount > 0
                                              ? r.count / maxCount
                                              : 0),
                                    heightFactor: 1,
                                    child: ColoredBox(color: r.color),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Attention extends StatelessWidget {
  const _Attention({
    required this.overdue,
    required this.noAction,
    required this.closeLate,
    required this.onTap,
  });

  final List<OpportunityItem> overdue;
  final List<OpportunityItem> noAction;
  final List<OpportunityItem> closeLate;
  final void Function(String title, List<OpportunityItem> deals, {String? help})
  onTap;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    final pending = overdue.length + noAction.length + closeLate.length;
    final items = [
      (
        KildeIcons.overdue,
        'Acción vencida',
        overdue,
        NereusTokens.danger,
        'La próxima acción agendada ya pasó.',
      ),
      (
        KildeIcons.alert,
        'Sin próxima acción',
        noAction,
        NereusTokens.amber,
        'Abiertas sin nada agendado.',
      ),
      (
        KildeIcons.due,
        'Cierre atrasado',
        closeLate,
        NereusTokens.danger,
        'La fecha de cierre estimada ya pasó y siguen abiertas.',
      ),
    ];
    return _Surface(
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
                for (final it in items)
                  _AttentionTile(
                    icon: it.$1,
                    label: it.$2,
                    count: it.$3.length,
                    color: it.$4,
                    onTap: it.$3.isEmpty
                        ? null
                        : () => onTap(it.$2, it.$3, help: it.$5),
                  ),
              ],
            ),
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
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final int count;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final active = count > 0;
    final tone = NereusTokens.status(
      context,
      active ? color : NereusTokens.emerald,
    );
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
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
      ),
    );
  }
}

/// Barras horizontales por grupo: cantidad, valor y proporción. Tocar una la
/// abre. Con más de [maxRows] grupos, el resto se resume en "Otros".
class DealBarList extends StatelessWidget {
  const DealBarList({
    super.key,
    required this.bars,
    required this.onTap,
    this.maxRows = 7,
    this.emptyText = 'Sin datos en este rango.',
  });

  final List<DealBar> bars;
  final ValueChanged<DealBar> onTap;
  final int maxRows;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    final total = bars.fold<int>(0, (s, b) => s + b.count);
    if (total == 0) return Text(emptyText, style: TextStyle(color: muted));
    final max = bars.fold<int>(0, (m, b) => b.count > m ? b.count : m);
    final head = bars.length > maxRows ? bars.take(maxRows - 1).toList() : bars;
    final rest = bars.length > maxRows
        ? bars.skip(maxRows - 1).toList()
        : const <DealBar>[];
    Widget row(DealBar b, {required bool tappable}) => InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: tappable && b.count > 0 ? () => onTap(b) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    b.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                Text(
                  b.value > 0 ? '${b.count} · ${clp(b.value)}' : '${b.count}',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                height: 8,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ColoredBox(color: NereusTokens.hairline(context)),
                    ),
                    Positioned.fill(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: max == 0
                              ? 0
                              : (b.count / max).clamp(0.0, 1.0),
                          heightFactor: 1,
                          child: ColoredBox(
                            color:
                                b.color ??
                                NereusTokens.status(
                                  context,
                                  NereusTokens.hydroBlue,
                                ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final b in head) row(b, tappable: true),
        if (rest.isNotEmpty)
          row(
            DealBar(
              key: '__others__',
              label: 'Otros (${rest.length})',
              deals: [for (final b in rest) ...b.deals],
            ),
            tappable: true,
          ),
      ],
    );
  }
}
