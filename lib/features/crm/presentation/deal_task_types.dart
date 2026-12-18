import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/deal_tasks.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/deal_task_providers.dart';

/// Configura los tipos de tarea: valor y puntos de cada uno, y tipos propios.
Future<void> showTaskTypesManager(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _TypesDialog());

class _TypesDialog extends ConsumerWidget {
  const _TypesDialog();

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, {
    TaskTypeItem? type,
  }) async {
    final label = TextEditingController(text: type?.label);
    final value = TextEditingController(
      text: type == null || type.value == 0
          ? ''
          : type.value.round().toString(),
    );
    final points = TextEditingController(
      text: type == null || type.points == 0 ? '' : '${type.points}',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(type == null ? 'Nuevo tipo de tarea' : type.label),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (type == null || type.custom)
              TextField(
                controller: label,
                autofocus: type == null,
                decoration: const InputDecoration(labelText: 'Nombre'),
              ),
            TextField(
              controller: points,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Puntos'),
            ),
            TextField(
              controller: value,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Valor (CLP)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    if (type == null && label.text.trim().isEmpty) return;
    try {
      await ref
          .read(crmRepositoryProvider)
          .saveTaskType(
            rowId: type?.rowId,
            key: type?.key,
            label: type == null || type.custom ? label.text.trim() : null,
            value: double.tryParse(value.text.trim()) ?? 0,
            points: int.tryParse(points.text.trim()) ?? 0,
          );
      ref.invalidate(taskTypesProvider);
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final types = [
      for (final t
          in ref.watch(taskTypesProvider).value ?? const <TaskTypeItem>[])
        if (offeredTaskType(t)) t,
    ];
    return AlertDialog(
      title: const Text('Tipos de tarea'),
      content: SizedBox(
        width: 460,
        height: 420,
        child: ListView(
          children: [
            for (final t in types)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(t.label),
                subtitle: Text(
                  [
                    if (t.custom) 'Propio' else 'Base',
                    '${t.points} pts',
                    if (t.value > 0) clp(t.value),
                  ].join(' · '),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Editar valor y puntos',
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      onPressed: () => _edit(context, ref, type: t),
                    ),
                    if (t.custom && t.rowId != null)
                      IconButton(
                        tooltip: 'Eliminar tipo',
                        icon: const Icon(Icons.delete_outline, size: 18),
                        onPressed: () async {
                          final ok = await confirmAction(
                            context,
                            title: 'Eliminar tipo',
                            message: '¿Eliminar "${t.label}"?',
                            confirmLabel: 'Eliminar',
                            destructive: true,
                          );
                          if (!ok) return;
                          await ref
                              .read(crmRepositoryProvider)
                              .deleteTaskType(t.rowId!);
                          ref.invalidate(taskTypesProvider);
                        },
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: () => _edit(context, ref),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Tipo propio'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}
