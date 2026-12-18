import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_board.dart';
import 'package:nereus_app/features/crm/domain/lead_indicators.dart';
import 'package:nereus_app/features/crm/domain/lead_priority.dart';

/// Tabla de un informe. Las celdas son `String`, `int` o `double`; el XLSX
/// conserva los números y el PDF los imprime.
class ReportSheet {
  const ReportSheet({
    required this.name,
    required this.title,
    required this.headers,
    required this.rows,
    this.widths,
    this.kpis = false,
  });

  /// Anchos relativos de las columnas en el PDF (por defecto: la primera más
  /// ancha y el resto iguales).
  final List<double>? widths;

  /// En el PDF se dibuja como recuadros de cifras en vez de tabla.
  final bool kpis;

  /// Nombre de la hoja en el Excel (máx. 31 caracteres).
  final String name;
  final String title;
  final List<String> headers;
  final List<List<Object>> rows;
}

/// Informe exportable: se arma una vez y se escribe como XLSX o PDF.
class Report {
  const Report({
    required this.title,
    required this.subtitle,
    required this.filename,
    required this.sheets,
  });

  final String title;
  final String subtitle;

  /// Nombre base del archivo, sin extensión.
  final String filename;
  final List<ReportSheet> sheets;
}

String _day(DateTime? d) => d == null ? '' : NereusFormat.date(d);

String _outcomeLabel(String? outcome) => switch (outcome) {
  'with_requirement' => 'Con requerimiento',
  'without_requirement' => 'Sin requerimiento',
  _ => 'No contactado',
};

ReportSheet leadsSheet(List<LeadItem> leads) => ReportSheet(
  name: 'Prospectos',
  title: 'Prospectos (${leads.length})',
  headers: const [
    'Nombre',
    'Empresa',
    'Cargo',
    'Correo',
    'Teléfono',
    'Estado',
    'Prioridad',
    'Requerimiento',
    'Fecha del requerimiento',
    'Responsable',
    'Último requerimiento',
    'Último contacto',
    'Fecha de creación',
  ],
  widths: const [
    2.0,
    2.2,
    1.3,
    2.9,
    1.6,
    1.2,
    1.3,
    1.7,
    1.6,
    1.8,
    2.4,
    1.6,
    1.6,
  ],
  rows: [
    for (final l in leads)
      [
        l.name,
        l.company ?? '',
        l.jobTitleName ?? '',
        l.email ?? '',
        l.phone ?? '',
        leadStatusLabel(l.status),
        LeadPriority.of(l.priority).label,
        _outcomeLabel(l.requirementOutcome),
        if (l.requirementDueDate == null)
          ''
        else
          NereusFormat.dateOf(l.requirementDueDate!),
        l.requirementAssignedToName ?? l.assignedToName ?? '',
        leadLastRequirementValue(l),
        _day(l.lastContactAt),
        _day(l.createdAt),
      ],
  ],
);

/// Informe de los prospectos visibles (ya con rango, búsqueda y filtros).
Report leadsReport(
  List<LeadItem> leads, {
  required String rangeLabel,
  required DateTime now,
}) => Report(
  title: 'Prospectos',
  subtitle: '$rangeLabel · generado el ${NereusFormat.dateOf(now)}',
  filename: 'prospectos-${_iso(now)}',
  sheets: [leadsSheet(leads)],
);

/// Informe de la Agenda: personas de contacto agrupadas por empresa.
Report agendaReport(
  List<LeadItem> leads, {
  required String rangeLabel,
  required DateTime now,
}) {
  final sorted = [...leads]
    ..sort((a, b) {
      final c = (a.company ?? '').toLowerCase().compareTo(
        (b.company ?? '').toLowerCase(),
      );
      return c != 0 ? c : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  return Report(
    title: 'Agenda de contactos',
    subtitle: '$rangeLabel · generado el ${NereusFormat.dateOf(now)}',
    filename: 'agenda-${_iso(now)}',
    sheets: [
      ReportSheet(
        name: 'Agenda',
        title: 'Contactos (${sorted.length})',
        headers: const ['Empresa', 'Nombre', 'Cargo', 'Correo', 'Teléfono'],
        widths: const [2.4, 2.2, 1.8, 3.0, 1.6],
        rows: [
          for (final l in sorted)
            [
              if ((l.company ?? '').trim().isEmpty)
                'Sin empresa'
              else
                l.company!,
              l.name,
              l.jobTitleName ?? '',
              l.email ?? '',
              l.phone ?? '',
            ],
        ],
      ),
    ],
  );
}

String _iso(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

ReportSheet _barsSheet(String name, List<IndicatorBar> bars) => ReportSheet(
  name: name,
  title: name,
  headers: const ['Grupo', 'Prospectos', '% del total'],
  rows: [
    for (final b in bars) [b.label, b.count, b.percent],
  ],
);

/// Informe de Indicadores: un bloque por gráfico más el detalle del rango.
Report indicatorsReport(
  LeadIndicators indicators, {
  required String rangeLabel,
  required DateTime now,
}) {
  final conversion = indicators.conversionPct;
  return Report(
    title: 'Indicadores de venta',
    subtitle: '$rangeLabel · generado el ${NereusFormat.dateOf(now)}',
    filename: 'indicadores-venta-${_iso(now)}',
    sheets: [
      ReportSheet(
        name: 'Resumen',
        title: 'Resumen',
        kpis: true,
        headers: const ['Indicador', 'Valor'],
        rows: [
          ['Prospectos', indicators.total],
          [
            'Tasa de conversión (%)',
            if (conversion == null)
              ''
            else
              double.parse(conversion.toStringAsFixed(1)),
          ],
          ['Requerimientos abiertos', indicators.openRequirements.length],
          ['Requerimientos vencidos', indicators.overdueCount],
        ],
      ),
      ReportSheet(
        name: 'Embudo',
        title: 'Embudo',
        headers: const ['Etapa', 'Prospectos'],
        rows: [
          for (final s in indicators.funnel) [s.label, s.count],
        ],
      ),
      ReportSheet(
        name: 'Semanal',
        title: 'Evolución semanal',
        headers: const ['Semana desde', 'Creados', 'Contactados'],
        rows: [
          for (final w in indicators.weekly())
            [NereusFormat.dateOf(w.start), w.created, w.contacted],
        ],
      ),
      _barsSheet('Por origen', indicators.bars(IndicatorDim.source)),
      _barsSheet('Por responsable', indicators.bars(IndicatorDim.owner)),
      _barsSheet('Por urgencia', indicators.bars(IndicatorDim.priority)),
      _barsSheet('Por estado', indicators.bars(IndicatorDim.stage)),
      _barsSheet('Antigüedad', indicators.ageBars()),
      leadsSheet(indicators.leads),
    ],
  );
}
