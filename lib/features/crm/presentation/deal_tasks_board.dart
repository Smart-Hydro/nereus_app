import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/deal_tasks.dart';
import 'package:nereus_app/features/crm/presentation/deal_task_detail.dart';
import 'package:nereus_app/features/crm/presentation/deal_task_form.dart';
import 'package:nereus_app/features/crm/presentation/deal_task_types.dart';
import 'package:nereus_app/features/crm/presentation/case_ownership.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/deal_task_providers.dart';
import 'package:nereus_app/features/google/send_email_dialog.dart';

/// Mesa de trabajo de la oportunidad: tareas en un mini kanban
/// (Por hacer · En curso · Hecha) con responsable, tipo, prioridad y evidencia.
class DealTasksBoard extends ConsumerWidget {
  const DealTasksBoard({
    super.key,
    required this.opportunityId,
    required this.items,
    required this.loading,
    required this.canWrite,
    required this.onChanged,
    this.foreignOwner,
  });

  /// Responsable del caso cuando no es quien consulta; activa el aviso previo.
  final String? foreignOwner;

  final String opportunityId;
  final List<FollowUpItem> items;
  final bool loading;
  final bool canWrite;
  final Future<void> Function() onChanged;

  Future<void> _create(BuildContext context, String status) async {
    if (!await _confirmForeign(context)) return;
    if (!context.mounted) return;
    final saved = await showEntitySheet<bool>(
      context: context,
      title: 'Nueva tarea',
      child: DealTaskForm(opportunityId: opportunityId, status: status),
    );
    if (saved ?? false) await onChanged();
  }

  Future<bool> _confirmForeign(BuildContext context) async {
    final owner = foreignOwner;
    if (owner == null) return true;
    return confirmForeignAction(context, ownerLabel: owner, items: items);
  }

  /// Crea una tarea con solo el título: tipo Tarea, responsable quien la crea.
  Future<void> _quickAdd(
    BuildContext context,
    WidgetRef ref,
    TaskColumn column,
    String text,
  ) async {
    if (!await _confirmForeign(context)) return;
    try {
      await ref
          .read(crmRepositoryProvider)
          .createActivity(
            opportunityId: opportunityId,
            activityType: 'TASK',
            description: text,
            status: column.key,
          );
      await onChanged();
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _move(
    BuildContext context,
    WidgetRef ref,
    FollowUpItem task,
    TaskColumn to,
  ) async {
    if (task.taskStatus == to.key) return;
    try {
      if (to == TaskColumn.done) {
        if (await completeTaskWithEvidence(context, task)) await onChanged();
        return;
      }
      await ref.read(crmRepositoryProvider).updateActivity(task.id, {
        'status': to.key,
      });
      await onChanged();
      // En curso: ofrece dejar notas y adjuntar recursos para registrar mejor.
      if (to == TaskColumn.doing && context.mounted) {
        await showTaskProgress(context, task, onChanged);
      }
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final groups = groupTasks(items, now);
    final progress = TaskProgress.of(items, now);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? NereusTokens.darkMuted : NereusTokens.inkMuted;
    final wide = MediaQuery.sizeOf(context).width >= 760;

    Widget column(TaskColumn c) => _TaskColumn(
      column: c,
      tasks: groups[c]!,
      canWrite: canWrite,
      now: now,
      onAdd: () => _create(context, c.key),
      onQuickAdd: (text) => _quickAdd(context, ref, c, text),
      onDrop: (task) => _move(context, ref, task, c),
      onOpen: (task) => _openTask(context, ref, task),
      onMove: (task, to) => _move(context, ref, task, to),
      onDelete: (task) async {
        final ok = await confirmAction(
          context,
          title: 'Eliminar tarea',
          message: '¿Eliminar "${task.description}"?',
          confirmLabel: 'Eliminar',
          destructive: true,
        );
        if (!ok) return;
        await ref.read(crmRepositoryProvider).deleteActivity(task.id);
        await onChanged();
      },
    );

    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Tareas',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (canWrite) ...[
                IconButton(
                  tooltip: 'Tipos de tarea, valor y puntos',
                  icon: const Icon(Icons.tune, size: 20),
                  onPressed: () async {
                    await showTaskTypesManager(context);
                    ref.invalidate(taskTypesProvider);
                    await onChanged();
                  },
                ),
                FilledButton.icon(
                  onPressed: () => _create(context, 'todo'),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Nueva tarea'),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress.fraction,
                    minHeight: 6,
                    color: NereusTokens.emerald,
                    backgroundColor: NereusTokens.emerald.withValues(
                      alpha: 0.15,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                progress.total == 0
                    ? 'Sin tareas'
                    : '${progress.done} de ${progress.total} hechas'
                          '${progress.points > 0 ? ' · ${progress.pointsDone}/${progress.points} pts' : ''}',
                style: TextStyle(fontSize: 12.5, color: muted),
              ),
              if (progress.overdue > 0) ...[
                const SizedBox(width: 8),
                Text(
                  '${progress.overdue} vencida${progress.overdue == 1 ? '' : 's'}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: NereusTokens.status(context, NereusTokens.danger),
                  ),
                ),
              ],
            ],
          ),
          if (loading) const LinearProgressIndicator(),
          const SizedBox(height: 14),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final c in TaskColumn.values) ...[
                  Expanded(child: column(c)),
                  if (c != TaskColumn.done) const SizedBox(width: 12),
                ],
              ],
            )
          else
            Column(children: [for (final c in TaskColumn.values) column(c)]),
        ],
      ),
    );
  }

  Future<void> _openTask(
    BuildContext context,
    WidgetRef ref,
    FollowUpItem task,
  ) async {
    if (!canWrite) return;
    if (task.taskStatus == 'done') {
      await showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          title: Text(task.description),
          content: SizedBox(
            width: 440,
            child: TaskEvidence(task: task, onChanged: onChanged),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      );
      return;
    }
    final draft = task.routeEmail;
    if (draft != null && draft.awaitingReview) {
      // Correo de una ruta: se revisa y se envía desde aquí mismo.
      final sent = await showRouteEmailDialog(context, draft: draft);
      if (sent ?? false) await onChanged();
      return;
    }
    final saved = await showEntitySheet<bool>(
      context: context,
      title: 'Editar tarea',
      child: DealTaskForm(opportunityId: opportunityId, initial: task),
    );
    if (saved ?? false) await onChanged();
  }
}

class _TaskColumn extends StatelessWidget {
  const _TaskColumn({
    required this.column,
    required this.tasks,
    required this.canWrite,
    required this.now,
    required this.onAdd,
    required this.onQuickAdd,
    required this.onDrop,
    required this.onOpen,
    required this.onMove,
    required this.onDelete,
  });

  final TaskColumn column;
  final List<FollowUpItem> tasks;
  final bool canWrite;
  final DateTime now;
  final VoidCallback onAdd;
  final ValueChanged<String> onQuickAdd;
  final ValueChanged<FollowUpItem> onDrop;
  final ValueChanged<FollowUpItem> onOpen;
  final void Function(FollowUpItem, TaskColumn) onMove;
  final ValueChanged<FollowUpItem> onDelete;

  @override
  Widget build(BuildContext context) {
    final color = column.color;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? NereusTokens.darkMuted : NereusTokens.inkMuted;
    return DragTarget<FollowUpItem>(
      onWillAcceptWithDetails: (d) =>
          canWrite && d.data.taskStatus != column.key,
      onAcceptWithDetails: (d) => onDrop(d.data),
      builder: (context, candidates, _) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
        decoration: BoxDecoration(
          color: color.withValues(
            alpha: candidates.isNotEmpty ? 0.16 : (dark ? 0.07 : 0.055),
          ),
          borderRadius: BorderRadius.circular(NereusTokens.radiusMd),
          border: Border.all(color: color.withValues(alpha: 0.22)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(column.icon, size: 16, color: color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    column.label,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${tasks.length}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: NereusTokens.readable(context, color),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (tasks.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  canWrite ? 'Arrastra tareas aquí' : 'Sin tareas',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ),
            for (final task in tasks)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _TaskCard(
                  task: task,
                  now: now,
                  color: color,
                  canWrite: canWrite,
                  onOpen: () => onOpen(task),
                  onMove: (to) => onMove(task, to),
                  onDelete: () => onDelete(task),
                ),
              ),
            if (canWrite && column != TaskColumn.done)
              _QuickAdd(onSubmit: onQuickAdd, onMore: onAdd),
          ],
        ),
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.now,
    required this.color,
    required this.canWrite,
    required this.onOpen,
    required this.onMove,
    required this.onDelete,
  });

  final FollowUpItem task;
  final DateTime now;
  final Color color;
  final bool canWrite;
  final VoidCallback onOpen;
  final ValueChanged<TaskColumn> onMove;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? NereusTokens.darkMuted : NereusTokens.inkMuted;
    final red = NereusTokens.status(context, NereusTokens.danger);
    final late = taskOverdue(task, now);
    final due = (task.endAt ?? task.scheduledAt)?.toLocal();
    final who = task.assignedToName ?? task.createdByName;
    final done = task.taskStatus == 'done';

    final card = GlassCard(
      onTap: onOpen,
      padding: const EdgeInsets.all(10),
      semanticLabel: task.description,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Pill(task.label, NereusTokens.readable(context, color), color),
              if (task.priority == 'high') ...[
                const SizedBox(width: 6),
                Tooltip(
                  message: 'Prioridad alta',
                  child: Icon(Icons.flag, size: 14, color: red),
                ),
              ],
              const Spacer(),
              if (canWrite)
                PopupMenuButton<String>(
                  tooltip: 'Acciones',
                  padding: EdgeInsets.zero,
                  onSelected: (v) {
                    if (v == 'delete') return onDelete();
                    onMove(TaskColumn.of(v));
                  },
                  itemBuilder: (_) => [
                    for (final c in TaskColumn.values)
                      if (c.key != task.taskStatus)
                        PopupMenuItem(
                          value: c.key,
                          child: Text('Mover a ${c.label}'),
                        ),
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('Eliminar'),
                    ),
                  ],
                  child: Icon(Icons.more_horiz, size: 18, color: muted),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            task.description,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              decoration: done ? TextDecoration.lineThrough : null,
              color: done ? muted : null,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (who != null && who.isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 9,
                      backgroundColor: color.withValues(alpha: 0.18),
                      child: Text(
                        taskInitials(who),
                        style: const TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      who.split(' ').first,
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ),
              if (due != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.event, size: 13, color: late ? red : muted),
                    const SizedBox(width: 3),
                    Text(
                      late
                          ? 'Venció ${NereusFormat.date(due)}'
                          : NereusFormat.date(due),
                      style: TextStyle(
                        fontSize: 12,
                        color: late ? red : muted,
                        fontWeight: late ? FontWeight.w700 : null,
                      ),
                    ),
                  ],
                ),
              if (task.points > 0)
                Text(
                  '${task.points} pts',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              if (task.filesCount > 0)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.attach_file, size: 13, color: muted),
                    Text(
                      '${task.filesCount}',
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ),
              if (!done && (task.routeEmail?.awaitingReview ?? false))
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.mark_email_unread_outlined,
                      size: 13,
                      color: color,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      'Revisar y enviar',
                      style: TextStyle(
                        fontSize: 12,
                        color: NereusTokens.readable(context, color),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              if (done && task.completionNote.isNotEmpty)
                Tooltip(
                  message: task.completionNote,
                  child: Icon(Icons.notes, size: 13, color: muted),
                ),
            ],
          ),
        ],
      ),
    );

    if (!canWrite || MediaQuery.sizeOf(context).width < 760) return card;
    return Draggable<FollowUpItem>(
      data: task,
      affinity: Axis.horizontal,
      feedback: Material(
        color: Colors.transparent,
        child: SizedBox(width: 260, child: Opacity(opacity: 0.92, child: card)),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: card),
      child: card,
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, this.fg, this.base);

  final String text;
  final Color fg;
  final Color base;

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: base.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: fg,
          ),
        ),
      ),
    );
  }
}

String taskInitials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  final letters = parts.take(2).map((p) => p[0].toUpperCase()).join();
  return letters.isEmpty ? '?' : letters;
}

/// "Agregar" en la columna: escribe el título y Enter; "Más opciones" abre el
/// formulario completo (tipo, responsable, prioridad, fecha).
class _QuickAdd extends StatefulWidget {
  const _QuickAdd({required this.onSubmit, required this.onMore});

  final ValueChanged<String> onSubmit;
  final VoidCallback onMore;

  @override
  State<_QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends State<_QuickAdd> {
  final _controller = TextEditingController();
  var _open = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();
    widget.onSubmit(text);
  }

  @override
  Widget build(BuildContext context) {
    if (!_open) {
      return TextButton.icon(
        onPressed: () => setState(() => _open = true),
        icon: const Icon(Icons.add, size: 16),
        label: const Text('Agregar'),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: TextField(
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          isDense: true,
          hintText: 'Título de la tarea y Enter',
          suffixIcon: IconButton(
            tooltip: 'Más opciones',
            icon: const Icon(Icons.tune, size: 18),
            onPressed: widget.onMore,
          ),
        ),
      ),
    );
  }
}
