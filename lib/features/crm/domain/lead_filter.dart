import 'package:flutter/foundation.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_board.dart';

/// Filtros ortogonales de prospectos. Reemplaza las pastillas por string.
///
/// En el Kanban las columnas ya son el estado, así que ahí solo aplican
/// prioridad y salud. En Lista, Agenda y Mapa aplica también el estado.
@immutable
class LeadFilter {
  const LeadFilter({
    this.statuses = const {},
    this.priorities = const {},
    this.stale = false,
    this.overdue = false,
    this.includeClosed = false,
  });

  static const none = LeadFilter();

  /// Códigos de estado: NEW, CONTACTED, QUALIFIED, CONVERTED, LOST.
  final Set<String> statuses;

  /// Códigos de prioridad: URGENT, HIGH, NORMAL, LOW.
  final Set<String> priorities;

  /// Sin contacto hace [leadStaleDays] días o más.
  final bool stale;

  /// Requerimiento con fecha vencida.
  final bool overdue;

  /// Solo Lista/Agenda/Mapa: incluye convertidos, perdidos y archivados
  /// aunque no se haya elegido un estado.
  final bool includeClosed;

  /// Cantidad de filtros activos que se muestran como chips.
  int activeCount({required bool kanban}) =>
      (kanban ? 0 : statuses.length) +
      priorities.length +
      (stale ? 1 : 0) +
      (overdue ? 1 : 0) +
      (!kanban && includeClosed ? 1 : 0);

  bool isActive({required bool kanban}) => activeCount(kanban: kanban) > 0;

  static bool _closed(LeadItem l) =>
      l.status == 'CONVERTED' || l.status == 'ARCHIVED' || l.status == 'LOST';

  bool matches(LeadItem lead, {required bool kanban, DateTime? now}) {
    if (!kanban) {
      if (statuses.isNotEmpty) {
        final status = lead.status == 'ARCHIVED' ? 'LOST' : lead.status;
        if (!statuses.contains(status)) return false;
      } else if (!includeClosed && _closed(lead)) {
        return false;
      }
    }
    if (priorities.isNotEmpty && !priorities.contains(lead.priority)) {
      return false;
    }
    if (stale) {
      final days = leadDaysWithoutContact(lead, now: now);
      if (days == null || days < leadStaleDays) return false;
    }
    if (overdue && !leadRequirementOverdue(lead, now: now)) return false;
    return true;
  }

  LeadFilter copyWith({
    Set<String>? statuses,
    Set<String>? priorities,
    bool? stale,
    bool? overdue,
    bool? includeClosed,
  }) => LeadFilter(
    statuses: statuses ?? this.statuses,
    priorities: priorities ?? this.priorities,
    stale: stale ?? this.stale,
    overdue: overdue ?? this.overdue,
    includeClosed: includeClosed ?? this.includeClosed,
  );

  static Set<String> toggled(Set<String> set, String value) =>
      set.contains(value) ? ({...set}..remove(value)) : {...set, value};

  @override
  bool operator ==(Object other) =>
      other is LeadFilter &&
      setEquals(other.statuses, statuses) &&
      setEquals(other.priorities, priorities) &&
      other.stale == stale &&
      other.overdue == overdue &&
      other.includeClosed == includeClosed;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(statuses),
    Object.hashAllUnordered(priorities),
    stale,
    overdue,
    includeClosed,
  );
}
