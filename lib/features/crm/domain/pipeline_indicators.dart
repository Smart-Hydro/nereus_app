import 'package:nereus_app/features/crm/domain/crm_models.dart';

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
