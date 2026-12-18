import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/pipeline_indicators.dart';
import 'package:nereus_app/features/crm/domain/report.dart';

String _iso(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

ReportSheet _groupSheet(String title, List<DealBar> bars) => ReportSheet(
  name: title,
  title: title,
  headers: const ['Grupo', 'Oportunidades', 'Valor (CLP)'],
  rows: [
    for (final b in bars) [b.label, b.count, b.value.round()],
  ],
);

/// Informe de Indicadores del Pipeline: cifras, embudo, un bloque por gráfico
/// y el detalle de las oportunidades del rango.
Report pipelineReport(
  PipelineIndicators ind, {
  required String rangeLabel,
  required DateTime now,
}) {
  final conversion = ind.conversion;
  return Report(
    title: 'Indicadores del pipeline',
    subtitle: '$rangeLabel · generado el ${NereusFormat.dateOf(now)}',
    filename: 'indicadores-pipeline-${_iso(now)}',
    sheets: [
      ReportSheet(
        name: 'Resumen',
        title: 'Resumen',
        kpis: true,
        headers: const ['Indicador', 'Valor'],
        rows: [
          ['En juego (CLP)', ind.openValue.round()],
          ['Ponderado (CLP)', ind.weighted.round()],
          ['Oportunidades abiertas', ind.open.length],
          ['Ticket medio (CLP)', ind.averageTicket.round()],
          ['Ganadas', ind.won.length],
          ['Ganadas (CLP)', ind.wonValue.round()],
          ['Perdidas', ind.lost.length],
          [
            'Conversión (%)',
            if (conversion == null)
              ''
            else
              double.parse(conversion.toStringAsFixed(1)),
          ],
          ['Requieren atención', ind.needAttention.length],
          ['Cierre atrasado', ind.closeLate.length],
        ],
      ),
      ReportSheet(
        name: 'Embudo',
        title: 'Embudo por etapa',
        headers: const [
          'Etapa',
          'Oportunidades',
          'Valor (CLP)',
          'Ponderado (CLP)',
        ],
        rows: [
          for (final r in ind.funnel)
            [r.stage.name, r.count, r.value.round(), r.weighted.round()],
        ],
      ),
      _groupSheet('Por responsable', ind.byOwner()),
      _groupSheet('Por sector', ind.bySector()),
      _groupSheet('Por región', ind.byRegion()),
      _groupSheet('Antigüedad', ind.ageBars()),
      _groupSheet('Cierres estimados', ind.closingByMonth()),
      _groupSheet('Motivos de pérdida', ind.lostReasons()),
      ReportSheet(
        name: 'Oportunidades',
        title: 'Oportunidades (${ind.items.length})',
        headers: const [
          'Oportunidad',
          'Cliente',
          'Etapa',
          'Valor (CLP)',
          'Responsable',
          'Próxima acción',
          'Cierre estimado',
          'Creada',
        ],
        widths: const [3, 2.4, 1.6, 1.4, 1.6, 2.2, 1.4, 1.2],
        rows: [
          for (final d in ind.items)
            [
              d.title,
              d.clientName ?? '',
              d.stageName ?? '',
              d.estimatedValue.round(),
              d.assignedToName ?? '',
              d.nextActionLabel ?? '',
              if (d.expectedCloseDate == null)
                ''
              else
                NereusFormat.date(d.expectedCloseDate),
              if (d.createdAt == null) '' else NereusFormat.date(d.createdAt),
            ],
        ],
      ),
    ],
  );
}
