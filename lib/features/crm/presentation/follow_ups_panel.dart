import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/follow_up_groups.dart';

String _two(int value) => value.toString().padLeft(2, '0');

String followUpWhen(DateTime start, DateTime? end) {
  final from = start.toLocal();
  final base =
      '${from.day}/${from.month}/${from.year} '
      '${_two(from.hour)}:${_two(from.minute)}';
  if (end == null) return base;
  final to = end.toLocal();
  final sameDay = DateUtils.isSameDay(from, to);
  return '$base–${sameDay ? '' : '${to.day}/${to.month} '}'
      '${_two(to.hour)}:${_two(to.minute)}';
}

class FollowUpsPanel extends StatelessWidget {
  const FollowUpsPanel({
    required this.items,
    required this.loading,
    required this.onAdd,
    required this.onComplete,
    required this.onDelete,
    super.key,
  });

  final List<FollowUpItem> items;
  final bool loading;
  final VoidCallback? onAdd;
  final ValueChanged<String>? onComplete;
  final ValueChanged<String>? onDelete;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final groups = groupFollowUps(items);
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Seguimientos', style: text.titleLarge)),
              if (onAdd != null)
                TextButton(onPressed: onAdd, child: const Text('+ Registrar')),
            ],
          ),
          if (loading) const LinearProgressIndicator(),
          ..._group(
            context,
            'Tareas programadas',
            'No hay tareas programadas.',
            groups.scheduled,
          ),
          const SizedBox(height: 16),
          ..._group(
            context,
            'Tareas realizadas',
            'Todavía no hay tareas realizadas.',
            groups.done,
          ),
        ],
      ),
    );
  }

  List<Widget> _group(
    BuildContext context,
    String title,
    String empty,
    List<FollowUpItem> rows,
  ) {
    return [
      const SizedBox(height: 8),
      Text(
        '$title (${rows.length})',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      if (rows.isEmpty && !loading)
        Padding(padding: const EdgeInsets.only(top: 6), child: Text(empty)),
      for (final item in rows) _tile(context, item),
    ];
  }

  Widget _tile(BuildContext context, FollowUpItem item) {
    final done = followUpIsDone(item);
    final who = item.assignedToName ?? item.createdByName;
    final start = item.scheduledAt;
    return ListTile(
      key: ValueKey(item.id),
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        done ? Icons.check_circle : Icons.radio_button_unchecked,
        size: 18,
        color: done ? NereusTokens.emerald : null,
      ),
      title: Text(item.description),
      subtitle: Text(
        [
          activityTypeLabel(item.activityType),
          ?item.categoryName,
          if (start != null) followUpWhen(start, item.endAt),
          if (who != null) 'Responsable $who',
        ].join(' · '),
      ),
      trailing: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (!done && onComplete != null)
            TextButton(
              onPressed: () => onComplete!(item.id),
              child: const Text('Completar'),
            ),
          if (onDelete != null)
            IconButton(
              tooltip: 'Eliminar seguimiento',
              icon: const Icon(Icons.delete_outline, size: 18),
              onPressed: () => onDelete!(item.id),
            ),
        ],
      ),
    );
  }
}
