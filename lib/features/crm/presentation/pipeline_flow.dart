import 'package:flutter/material.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/pipeline_indicators.dart';

/// Cinta del recorrido de venta: un tramo por etapa abierta, del color de la
/// etapa y con ancho proporcional al valor que concentra. Es la firma visual
/// del Pipeline: se lee de un vistazo dónde está la plata.
class PipelineFlowRibbon extends StatelessWidget {
  const PipelineFlowRibbon({
    super.key,
    required this.stages,
    required this.items,
  });

  final List<OpportunityStageItem> stages;
  final List<OpportunityItem> items;

  @override
  Widget build(BuildContext context) {
    final open = [
      for (final s in stages)
        if (!s.isClosed) s,
    ]..sort((a, b) => a.order.compareTo(b.order));
    if (open.isEmpty) return const SizedBox.shrink();
    final colors = stageColors(stages);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? NereusTokens.darkMuted : NereusTokens.inkMuted;
    final rows = [
      for (final s in open)
        (
          stage: s,
          count: items.where((i) => i.stageId == s.id).length,
          value: items
              .where((i) => i.stageId == s.id)
              .fold<double>(0, (a, i) => a + i.estimatedValue),
        ),
    ];
    final total = rows.fold<double>(0, (a, r) => a + r.value);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < rows.length; i++)
            Expanded(
              flex: (total > 0 ? (rows[i].value / total * 100).round() : 1)
                  .clamp(12, 100),
              child: Tooltip(
                message:
                    '${rows[i].stage.name}: ${rows[i].count} negocios · '
                    '${clp(rows[i].value)}',
                child: Padding(
                  padding: EdgeInsets.only(right: i == rows.length - 1 ? 0 : 3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipPath(
                        clipper: _ChevronClipper(first: i == 0),
                        child: Container(
                          height: 10,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                colors[rows[i].stage.id]!.withValues(
                                  alpha: 0.75,
                                ),
                                colors[rows[i].stage.id]!,
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        rows[i].stage.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: muted,
                        ),
                      ),
                      Text(
                        clp(rows[i].value),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ChevronClipper extends CustomClipper<Path> {
  const _ChevronClipper({required this.first});

  final bool first;

  @override
  Path getClip(Size size) {
    const tip = 8.0;
    return Path()
      ..moveTo(0, 0)
      ..lineTo(size.width - tip, 0)
      ..lineTo(size.width, size.height / 2)
      ..lineTo(size.width - tip, size.height)
      ..lineTo(0, size.height)
      ..lineTo(first ? 0 : tip, size.height / 2)
      ..close();
  }

  @override
  bool shouldReclip(_ChevronClipper old) => old.first != first;
}
