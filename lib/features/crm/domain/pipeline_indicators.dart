import 'package:flutter/painting.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_calendar.dart';
import 'package:nereus_app/features/crm/domain/lead_date_range.dart';
import 'package:nereus_app/features/crm/domain/pipeline_fields.dart';

/// Estado de atención de una oportunidad abierta.
enum DealHealth {
  /// Tiene próxima acción vigente.
  ok,

  /// No tiene próxima acción agendada.
  noAction,

  /// La próxima acción ya venció.
  overdue,
}

DealHealth dealHealthOf(OpportunityItem item, DateTime now) {
  final type = item.nextActionType;
  if (type == null || type.isEmpty) return DealHealth.noAction;
  final when = DateTime.tryParse(item.nextActionAt ?? '');
  if (when != null && when.isBefore(now)) return DealHealth.overdue;
  return DealHealth.ok;
}

/// El cierre estimado ya pasó y la oportunidad sigue abierta.
bool dealCloseLate(OpportunityItem item, DateTime now) {
  if (item.isWon || item.isLost) return false;
  final close = DateTime.tryParse(item.expectedCloseDate ?? '');
  if (close == null) return false;
  final today = DateTime(now.year, now.month, now.day);
  return close.isBefore(today);
}

/// Indicadores de una etapa para el encabezado de su columna.
class StageStats {
  const StageStats({
    required this.count,
    required this.total,
    required this.weighted,
    required this.noAction,
    required this.overdue,
  });

  final int count;
  final double total;
  final double weighted;
  final int noAction;
  final int overdue;

  /// Oportunidades que piden atención (sin acción o vencidas).
  int get attention => noAction + overdue;
}

StageStats stageStatsOf(
  Iterable<OpportunityItem> items,
  double probability,
  DateTime now, {
  bool closed = false,
}) {
  var count = 0;
  var total = 0.0;
  var noAction = 0;
  var overdue = 0;
  for (final item in items) {
    count++;
    total += item.estimatedValue;
    if (closed) continue;
    switch (dealHealthOf(item, now)) {
      case DealHealth.noAction:
        noAction++;
      case DealHealth.overdue:
        overdue++;
      case DealHealth.ok:
        break;
    }
  }
  return StageStats(
    count: count,
    total: total,
    weighted: closed ? total : total * probability / 100,
    noAction: noAction,
    overdue: overdue,
  );
}

/// Ganadas sobre cerradas (ganadas + perdidas), 0–100; null sin cierres.
double? winRate(int won, int lost) {
  final closed = won + lost;
  if (closed == 0) return null;
  return won * 100 / closed;
}

/// Color de cada etapa por id. Usa el de la API si viene y no se repite; si
/// no, la paleta por defecto en orden. Ganada es verde y perdida es roja.
Map<String, Color> stageColors(List<OpportunityStageItem> stages) {
  final sorted = [...stages]..sort((a, b) => a.order.compareTo(b.order));
  final palette = [
    for (final d in defaultWaterStages)
      if (!d.closed) colorFromHex(d.color),
  ];
  final used = <int>{};
  final result = <String, Color>{};
  var next = 0;
  for (final stage in sorted) {
    if (stage.isClosed) {
      result[stage.id] = stage.isWon
          ? NereusTokens.emerald
          : NereusTokens.danger;
      continue;
    }
    final own = (stage.color ?? '').replaceAll('#', '').length == 6
        ? colorFromHex(stage.color)
        : null;
    if (own != null && !used.contains(own.toARGB32())) {
      used.add(own.toARGB32());
      result[stage.id] = own;
      continue;
    }
    var pick = palette[next % palette.length];
    while (used.contains(pick.toARGB32()) && next < palette.length * 2) {
      next++;
      pick = palette[next % palette.length];
    }
    next++;
    used.add(pick.toARGB32());
    result[stage.id] = pick;
  }
  return result;
}

/// Grupo de oportunidades para una barra de Indicadores.
class DealBar {
  const DealBar({
    required this.key,
    required this.label,
    required this.deals,
    this.color,
  });

  final String key;
  final String label;
  final List<OpportunityItem> deals;
  final Color? color;

  int get count => deals.length;
  double get value => deals.fold(0, (sum, d) => sum + d.estimatedValue);
}

/// Una etapa del embudo con lo que tiene dentro.
class FunnelRow {
  const FunnelRow({
    required this.stage,
    required this.color,
    required this.deals,
    required this.weighted,
  });

  final OpportunityStageItem stage;
  final Color color;
  final List<OpportunityItem> deals;
  final double weighted;

  int get count => deals.length;
  double get value => deals.fold(0, (sum, d) => sum + d.estimatedValue);
}

/// Cifras del Pipeline sobre las oportunidades ya cargadas.
class PipelineIndicators {
  PipelineIndicators(
    this.items,
    this.stages, {
    DateTime? now,
    Map<String, String> sectorNames = const {},
  }) : now = now ?? DateTime.now(),
       _sectorNames = sectorNames {
    final byId = {for (final s in stages) s.id: s};
    for (final item in items) {
      final st = byId[item.stageId];
      final won = item.isWon || (st?.isWon ?? false);
      final lost = item.isLost || (st?.isLost ?? false);
      if (won) {
        this.won.add(item);
      } else if (lost) {
        this.lost.add(item);
      } else {
        open.add(item);
        weighted +=
            item.estimatedValue * ((st?.probability ?? item.probability) / 100);
      }
    }
  }

  final List<OpportunityItem> items;
  final List<OpportunityStageItem> stages;
  final DateTime now;
  final Map<String, String> _sectorNames;

  final open = <OpportunityItem>[];
  final won = <OpportunityItem>[];
  final lost = <OpportunityItem>[];
  double weighted = 0;

  static double _sum(Iterable<OpportunityItem> l) =>
      l.fold(0, (s, d) => s + d.estimatedValue);

  double get openValue => _sum(open);
  double get wonValue => _sum(won);
  double get lostValue => _sum(lost);
  double? get conversion => winRate(won.length, lost.length);

  /// Valor medio de las abiertas que tienen valor.
  double get averageTicket {
    final valued = open.where((d) => d.estimatedValue > 0).toList();
    return valued.isEmpty ? 0 : _sum(valued) / valued.length;
  }

  List<OpportunityItem> get needAttention => [
    for (final d in open)
      if (dealHealthOf(d, now) != DealHealth.ok) d,
  ];

  List<OpportunityItem> get closeLate => [
    for (final d in open)
      if (dealCloseLate(d, now)) d,
  ];

  /// Una fila por etapa, en orden, con su color.
  List<FunnelRow> get funnel {
    final colors = stageColors(stages);
    final sorted = [...stages]..sort((a, b) => a.order.compareTo(b.order));
    return [
      for (final stage in sorted)
        () {
          final deals = [
            for (final d in items)
              if (d.stageId == stage.id) d,
          ];
          return FunnelRow(
            stage: stage,
            color: colors[stage.id] ?? NereusTokens.hydroBlue,
            deals: deals,
            weighted: stage.isClosed
                ? _sum(deals)
                : _sum(deals) * stage.probability / 100,
          );
        }(),
    ];
  }

  List<DealBar> _group(
    Iterable<OpportunityItem> source,
    String Function(OpportunityItem) keyOf,
    String Function(String) labelOf,
  ) {
    final map = <String, List<OpportunityItem>>{};
    for (final d in source) {
      map.putIfAbsent(keyOf(d), () => []).add(d);
    }
    final bars = [
      for (final e in map.entries)
        DealBar(key: e.key, label: labelOf(e.key), deals: e.value),
    ]..sort((a, b) => b.count.compareTo(a.count));
    return bars;
  }

  List<DealBar> byOwner() => _group(
    open,
    (d) => d.assignedToName ?? '',
    (k) => k.isEmpty ? 'Sin responsable' : k,
  );

  List<DealBar> bySector() => _group(
    open,
    (d) => d.sectorId ?? '',
    (k) => k.isEmpty ? 'Sin sector' : (_sectorNames[k] ?? 'Otro sector'),
  );

  List<DealBar> byRegion() => _group(
    open,
    (d) => d.region,
    (k) => k.isEmpty ? 'Sin región' : (chileRegions[k] ?? k),
  );

  List<DealBar> lostReasons() => _group(
    lost,
    (d) => d.lostReasonName ?? d.lostReasonText ?? '',
    (k) => k.isEmpty ? 'Sin motivo' : k,
  );

  /// Abiertas según los días desde que se crearon.
  List<DealBar> ageBars() {
    const labels = ['0–7 días', '8–30 días', '31–90 días', 'Más de 90 días'];
    final buckets = List.generate(4, (_) => <OpportunityItem>[]);
    for (final d in open) {
      final created = d.createdAt;
      if (created == null) continue;
      final days = now.difference(created).inDays;
      buckets[days <= 7 ? 0 : (days <= 30 ? 1 : (days <= 90 ? 2 : 3))].add(d);
    }
    return [
      for (var i = 0; i < 4; i++)
        DealBar(key: 'age$i', label: labels[i], deals: buckets[i]),
    ];
  }

  /// Cierres estimados de las abiertas, del mes actual a [months] adelante.
  List<DealBar> closingByMonth({int months = 6}) {
    const names = [
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic',
    ];
    final bars = <DealBar>[];
    for (var i = 0; i < months; i++) {
      final month = DateTime(now.year, now.month + i);
      final deals = [
        for (final d in open)
          if (_closesIn(d, month)) d,
      ];
      bars.add(
        DealBar(
          key: 'm${month.year}-${month.month}',
          label: '${names[month.month - 1]} ${month.year}',
          deals: deals,
        ),
      );
    }
    return bars;
  }

  static bool _closesIn(OpportunityItem d, DateTime month) {
    final close = DateTime.tryParse(d.expectedCloseDate ?? '');
    return close != null &&
        close.year == month.year &&
        close.month == month.month;
  }
}

/// Oportunidades creadas dentro del rango (sin fecha: se mantienen).
List<OpportunityItem> dealsCreatedIn(
  List<OpportunityItem> items,
  LeadDateRange range,
) => [
  for (final d in items)
    if (range.contains(d.createdAt)) d,
];

/// Eventos del calendario del Pipeline: la próxima acción de cada oportunidad
/// y el cierre estimado de las abiertas. Reutiliza el modelo del calendario de
/// Prospectos: `leadId` lleva el id de la oportunidad y `leadName` el cliente.
List<LeadCalendarEvent> dealCalendarEvents(
  Iterable<OpportunityItem> items, {
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  final events = <LeadCalendarEvent>[];
  for (final d in items) {
    final closed = d.isWon || d.isLost;
    final type = d.nextActionType;
    final at = DateTime.tryParse(d.nextActionAt ?? '');
    if (!closed && type != null && type.isNotEmpty && at != null) {
      events.add(
        LeadCalendarEvent(
          id: 'act-${d.id}',
          type: 'activity',
          title: '${activityTypeLabel(type)} · ${d.title}',
          datetime: at,
          leadId: d.id,
          leadName: d.clientName,
          assignedToName: d.assignedToName,
          isOverdue: at.isBefore(today),
        ),
      );
    }
    final close = DateTime.tryParse(d.expectedCloseDate ?? '');
    if (!closed && close != null) {
      events.add(
        LeadCalendarEvent(
          id: 'close-${d.id}',
          type: 'close',
          title: 'Cierre estimado · ${d.title}',
          date: DateTime(close.year, close.month, close.day),
          leadId: d.id,
          leadName: d.clientName,
          assignedToName: d.assignedToName,
          isOverdue: dealCloseLate(d, today),
        ),
      );
    }
  }
  return events;
}
