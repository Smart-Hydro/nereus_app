import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_board.dart';
import 'package:nereus_app/features/crm/domain/lead_priority.dart';

/// Dimensiones por las que se agrupa y se filtra en Indicadores.
enum IndicatorDim { funnel, source, owner, priority, stage, age }

/// Filtro cruzado activo: una dimensión y la clave de un grupo.
class IndicatorFilter {
  const IndicatorFilter({
    required this.dim,
    required this.key,
    required this.label,
  });

  final IndicatorDim dim;
  final String key;
  final String label;

  bool sameAs(IndicatorFilter? other) =>
      other != null && other.dim == dim && other.key == key;
}

/// Una barra o segmento: cantidad y porcentaje sobre el total del grupo.
class IndicatorBar {
  const IndicatorBar({
    required this.dim,
    required this.key,
    required this.label,
    required this.count,
    required this.total,
  });

  final IndicatorDim dim;
  final String key;
  final String label;
  final int count;
  final int total;

  double get fraction => total == 0 ? 0 : count / total;
  int get percent => total == 0 ? 0 : (count * 100 / total).round();

  IndicatorFilter get filter =>
      IndicatorFilter(dim: dim, key: key, label: label);
}

/// Semana (lunes a domingo) con prospectos nuevos y últimos contactos.
class IndicatorWeek {
  const IndicatorWeek({
    required this.start,
    required this.created,
    required this.contacted,
  });

  final DateTime start;
  final int created;
  final int contacted;
}

/// Etapa del embudo calculada sobre los prospectos cargados (no inventa datos).
class IndicatorStage {
  const IndicatorStage({
    required this.key,
    required this.label,
    required this.count,
  });

  final String key;
  final String label;
  final int count;
}

const _none = '__none__';
const ageKeys = ['AGE_0_2', 'AGE_3_7', 'AGE_8_14', 'AGE_15'];
const _ageLabels = ['0-2 días', '3-7 días', '8-14 días', '15+ días'];

/// Cálculos de Indicadores sobre una lista de prospectos ya acotada por rango.
class LeadIndicators {
  LeadIndicators(this.leads, {DateTime? now}) : now = now ?? DateTime.now();

  final List<LeadItem> leads;
  final DateTime now;

  int get total => leads.length;

  /// Requerimientos abiertos: los que tienen requerimiento y no están cerrados.
  List<LeadItem> get openRequirements => [
    for (final l in leads)
      if (l.requirementOutcome == 'with_requirement' && !l.isClosed) l,
  ];

  int get overdueCount => [
    for (final l in leads)
      if (leadRequirementOverdue(l, now: now)) l,
  ].length;

  int get convertedCount => leads.where(_isWon).length;

  /// Prospectos convertidos en cliente (detalle de la tasa de conversión).
  List<LeadItem> get convertedLeads => [
    for (final l in leads)
      if (_isWon(l)) l,
  ];

  /// Conversión sobre el rango: ganados / total. Null sin prospectos.
  double? get conversionPct => total == 0 ? null : convertedCount * 100 / total;

  List<IndicatorStage> get funnel => [
    IndicatorStage(key: 'all', label: 'Prospectos', count: total),
    IndicatorStage(
      key: 'contacted',
      label: 'Contactados',
      count: leads.where(_isContacted).length,
    ),
    IndicatorStage(
      key: 'requirement',
      label: 'Con requerimiento',
      count: leads.where(_hasRequirement).length,
    ),
    IndicatorStage(
      key: 'opportunity',
      label: 'Con oportunidad',
      count: leads.where(_hasOpportunity).length,
    ),
    IndicatorStage(key: 'won', label: 'Ganados', count: convertedCount),
  ];

  List<IndicatorBar> bars(IndicatorDim dim) {
    final counts = <String, int>{};
    for (final lead in leads) {
      final key = keyOf(dim, lead);
      if (key == null) continue;
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final total = counts.values.fold<int>(0, (a, b) => a + b);
    final keys = _orderedKeys(dim, counts);
    return [
      for (final key in keys)
        IndicatorBar(
          dim: dim,
          key: key,
          label: labelOf(dim, key),
          count: counts[key] ?? 0,
          total: total,
        ),
    ];
  }

  /// Antigüedad de los requerimientos abiertos, en cuatro tramos.
  List<IndicatorBar> ageBars() {
    final open = openRequirements;
    final counts = {for (final k in ageKeys) k: 0};
    var noDate = 0;
    for (final lead in open) {
      final key = ageKeyOf(lead, now);
      if (key == null) {
        noDate++;
      } else {
        counts[key] = counts[key]! + 1;
      }
    }
    final total = open.length;
    return [
      for (var i = 0; i < ageKeys.length; i++)
        IndicatorBar(
          dim: IndicatorDim.age,
          key: ageKeys[i],
          label: _ageLabels[i],
          count: counts[ageKeys[i]]!,
          total: total,
        ),
      if (noDate > 0)
        IndicatorBar(
          dim: IndicatorDim.age,
          key: 'AGE_NONE',
          label: 'Sin fecha',
          count: noDate,
          total: total,
        ),
    ];
  }

  /// Últimas [weeks] semanas que terminan en la semana de [now].
  List<IndicatorWeek> weekly({int weeks = 8}) {
    final monday = _monday(now);
    final starts = [
      for (var i = weeks - 1; i >= 0; i--)
        DateTime(monday.year, monday.month, monday.day - 7 * i),
    ];
    int indexOf(DateTime? day) {
      if (day == null) return -1;
      final local = day.toLocal();
      final d = _monday(DateTime(local.year, local.month, local.day));
      return starts.indexWhere((s) => s.isAtSameMomentAs(d));
    }

    final created = List<int>.filled(weeks, 0);
    final contacted = List<int>.filled(weeks, 0);
    for (final lead in leads) {
      final c = indexOf(lead.createdAt);
      if (c >= 0) created[c]++;
      final t = indexOf(lead.lastContactAt);
      if (t >= 0) contacted[t]++;
    }
    return [
      for (var i = 0; i < weeks; i++)
        IndicatorWeek(
          start: starts[i],
          created: created[i],
          contacted: contacted[i],
        ),
    ];
  }

  /// Prospectos que pertenecen a [filter] dentro de este conjunto.
  List<LeadItem> leadsFor(IndicatorFilter filter) => [
    for (final lead in leads)
      if (matches(lead, filter)) lead,
  ];

  bool matches(LeadItem lead, IndicatorFilter filter) {
    if (filter.dim == IndicatorDim.funnel) {
      return switch (filter.key) {
        'contacted' => _isContacted(lead),
        'requirement' => _hasRequirement(lead),
        'opportunity' => _hasOpportunity(lead),
        'won' => _isWon(lead),
        _ => true,
      };
    }
    if (filter.dim == IndicatorDim.age) {
      return keyOf(IndicatorDim.age, lead) == filter.key;
    }
    return keyOf(filter.dim, lead) == filter.key;
  }

  /// Clave de grupo de un prospecto en [dim]; null si no aplica.
  String? keyOf(IndicatorDim dim, LeadItem lead) => switch (dim) {
    IndicatorDim.source => _nameOrNone(lead.sourceName),
    IndicatorDim.owner => _nameOrNone(
      lead.requirementAssignedToName ?? lead.assignedToName,
    ),
    IndicatorDim.priority => LeadPriority.normalize(lead.priority),
    IndicatorDim.stage => leadColumnOf(lead).name,
    IndicatorDim.age =>
      lead.requirementOutcome == 'with_requirement' && !lead.isClosed
          ? (ageKeyOf(lead, now) ?? 'AGE_NONE')
          : null,
    IndicatorDim.funnel => null,
  };

  String labelOf(IndicatorDim dim, String key) => switch (dim) {
    IndicatorDim.source => key == _none ? 'Sin origen' : key,
    IndicatorDim.owner => key == _none ? 'Sin responsable' : key,
    IndicatorDim.priority => LeadPriority.of(key).label,
    IndicatorDim.stage =>
      LeadColumn.values
          .firstWhere((c) => c.name == key, orElse: () => LeadColumn.lost)
          .label,
    IndicatorDim.age =>
      key == 'AGE_NONE'
          ? 'Sin fecha'
          : _ageLabels[ageKeys.indexOf(key).clamp(0, 3)],
    IndicatorDim.funnel => key,
  };

  List<String> _orderedKeys(IndicatorDim dim, Map<String, int> counts) {
    if (dim == IndicatorDim.priority) {
      return [for (final p in LeadPriority.all) p.code];
    }
    if (dim == IndicatorDim.stage) {
      return [for (final c in LeadColumn.values) c.name];
    }
    return counts.keys.toList()..sort((a, b) {
      final byCount = counts[b]!.compareTo(counts[a]!);
      return byCount != 0 ? byCount : a.compareTo(b);
    });
  }

  /// Antigüedad en días desde el último movimiento (último contacto o
  /// creación). Null si el prospecto no tiene ninguna de las dos fechas.
  static String? ageKeyOf(LeadItem lead, DateTime now) {
    final since = lead.lastContactAt ?? lead.createdAt;
    if (since == null) return null;
    final s = since.toLocal();
    final days = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(s.year, s.month, s.day)).inDays;
    if (days <= 2) return 'AGE_0_2';
    if (days <= 7) return 'AGE_3_7';
    if (days <= 14) return 'AGE_8_14';
    return 'AGE_15';
  }

  static bool _isContacted(LeadItem l) =>
      l.lastContactAt != null || l.requirementOutcome != null;
  static bool _hasRequirement(LeadItem l) =>
      l.requirementOutcome == 'with_requirement';
  static bool _hasOpportunity(LeadItem l) =>
      l.hasOpportunity || l.status == 'CONVERTED';
  static bool _isWon(LeadItem l) => l.status == 'CONVERTED';

  static String? _nameOrNone(String? name) {
    final clean = (name ?? '').trim();
    return clean.isEmpty ? _none : clean;
  }

  static DateTime _monday(DateTime d) =>
      DateTime(d.year, d.month, d.day - (d.weekday - DateTime.monday));
}
