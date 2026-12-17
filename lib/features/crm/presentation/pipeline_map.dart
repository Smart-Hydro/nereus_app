import 'package:flutter/material.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/pipeline_fields.dart';
import 'package:nereus_app/features/crm/domain/lead_records.dart';
import 'package:nereus_app/features/crm/presentation/deal_group_panel.dart';
import 'package:nereus_app/features/crm/presentation/prospectos_map.dart';

/// Mapa del Pipeline: oportunidades por región, con el mismo mapa de calor
/// que Prospectos. Las que no tienen región quedan aparte.
class PipelineMapView extends StatelessWidget {
  const PipelineMapView({
    super.key,
    required this.items,
    required this.stages,
    required this.onOpen,
  });

  final List<OpportunityItem> items;
  final List<OpportunityStageItem> stages;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final byId = {for (final s in stages) s.id: s};
    bool won(OpportunityItem d) => d.isWon || (byId[d.stageId]?.isWon ?? false);
    bool lost(OpportunityItem d) =>
        d.isLost || (byId[d.stageId]?.isLost ?? false);

    final groups = <String?, List<OpportunityItem>>{};
    for (final d in items) {
      groups.putIfAbsent(d.region.isEmpty ? null : d.region, () => []).add(d);
    }
    List<OpportunityItem> dealsOf(String? code) => groups[code] ?? const [];
    final rows = [
      for (final e in groups.entries)
        RegionSummary(
          code: e.key,
          name: e.key == null ? 'Sin región' : (chileRegions[e.key] ?? e.key!),
          prospects: e.value.length,
        ),
    ];

    String summary(String? code) {
      final deals = dealsOf(code);
      final open = deals.where((d) => !won(d) && !lost(d)).toList();
      final value = open.fold<double>(0, (s, d) => s + d.estimatedValue);
      final wonCount = deals.where(won).length;
      return '${open.length} abiertas · ${clp(value)} en juego · '
          '$wonCount ganadas';
    }

    return RegionMap(
      rows: rows,
      noun: 'oportunidades',
      nounOne: 'oportunidad',
      openLabel: 'Ver oportunidades',
      emptyText: 'No hay oportunidades con región en este rango.',
      detail: (row) => '${row.prospects} oportunidades · ${summary(row.code)}',
      rowDetail: (row) => summary(row.code),
      onOpen: (row) => showDealGroupPanel(
        context,
        title: row.name,
        deals: dealsOf(row.code),
        onOpen: onOpen,
      ),
    );
  }
}
