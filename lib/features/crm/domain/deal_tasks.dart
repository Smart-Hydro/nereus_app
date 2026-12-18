import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';

/// Columna del mini kanban de tareas de una oportunidad.
enum TaskColumn {
  todo('todo', 'Por hacer', Icons.radio_button_unchecked),
  doing('doing', 'En curso', Icons.timelapse),
  done('done', 'Hecha', Icons.check_circle);

  const TaskColumn(this.key, this.label, this.icon);

  final String key;
  final String label;
  final IconData icon;

  Color get color => switch (this) {
    todo => NereusTokens.hydroBlue,
    doing => NereusTokens.amber,
    done => NereusTokens.emerald,
  };

  static TaskColumn of(String key) =>
      values.firstWhere((c) => c.key == key, orElse: () => todo);
}

const taskPriorities = <String, String>{
  'high': 'Alta',
  'normal': 'Normal',
  'low': 'Baja',
};

/// Tipos que no se ofrecen ni se muestran: el registro automático de cambios
/// de etapa y los hitos de Strøm.
bool hiddenTaskType(String key) =>
    key == 'STAGE_CHANGE' || key.startsWith('strom_');

/// Tipos que se ofrecen al crear una tarea: los siete de siempre (Llamada,
/// Correo, Reunión, Visita, Nota, Tarea, Otro) y los que cree el equipo.
const baseTaskTypes = [
  'CALL',
  'EMAIL',
  'MEETING',
  'VISIT',
  'NOTE',
  'TASK',
  'OTHER',
];

bool offeredTaskType(TaskTypeItem t) =>
    t.custom || baseTaskTypes.contains(t.key);

/// Las tareas del tablero: solo las que crea y trabaja el equipo.
List<FollowUpItem> boardTasks(List<FollowUpItem> items) => [
  for (final item in items)
    if (!hiddenTaskType(item.activityType)) item,
];

bool taskOverdue(FollowUpItem item, DateTime now) {
  if (item.taskStatus == 'done') return false;
  final due = item.endAt ?? item.scheduledAt;
  return due != null && due.isBefore(now);
}

int _priorityRank(String p) => switch (p) {
  'high' => 0,
  'normal' => 1,
  _ => 2,
};

/// Tareas por columna; dentro de cada una, vencidas primero, luego prioridad y
/// fecha (las hechas, de la más reciente a la más antigua).
Map<TaskColumn, List<FollowUpItem>> groupTasks(
  List<FollowUpItem> items,
  DateTime now,
) {
  final result = {for (final c in TaskColumn.values) c: <FollowUpItem>[]};
  for (final item in boardTasks(items)) {
    result[TaskColumn.of(item.taskStatus)]!.add(item);
  }
  for (final entry in result.entries) {
    if (entry.key == TaskColumn.done) {
      entry.value.sort(
        (a, b) => (b.completedAt ?? DateTime(0)).compareTo(
          a.completedAt ?? DateTime(0),
        ),
      );
      continue;
    }
    entry.value.sort((a, b) {
      final late =
          (taskOverdue(b, now) ? 1 : 0) - (taskOverdue(a, now) ? 1 : 0);
      if (late != 0) return late;
      final p = _priorityRank(a.priority) - _priorityRank(b.priority);
      if (p != 0) return p;
      return (a.scheduledAt ?? DateTime(9999)).compareTo(
        b.scheduledAt ?? DateTime(9999),
      );
    });
  }
  return result;
}

/// Avance de las tareas de una oportunidad.
class TaskProgress {
  const TaskProgress({
    required this.total,
    required this.done,
    required this.overdue,
    required this.points,
    required this.pointsDone,
  });

  factory TaskProgress.of(List<FollowUpItem> items, DateTime now) {
    final tasks = boardTasks(items);
    final done = tasks.where((t) => t.taskStatus == 'done');
    return TaskProgress(
      total: tasks.length,
      done: done.length,
      overdue: tasks.where((t) => taskOverdue(t, now)).length,
      points: tasks.fold(0, (a, t) => a + t.points),
      pointsDone: done.fold(0, (a, t) => a + t.points),
    );
  }

  final int total;
  final int done;
  final int overdue;
  final int points;
  final int pointsDone;

  double get fraction => total == 0 ? 0 : done / total;
}
