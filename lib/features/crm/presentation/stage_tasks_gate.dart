import 'package:flutter/material.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/features/crm/data/crm_repository.dart';

/// Mueve la oportunidad de etapa. Si la etapa actual tiene tareas abiertas, la
/// API lo bloquea: se muestran las tareas y se permite avanzar igual con un
/// motivo (queda en el historial).
///
/// Devuelve `true` si se movió y `false` si la persona canceló. Cualquier otro
/// error se relanza para que lo muestre quien llamó.
Future<bool> moveDealOrAsk(
  BuildContext context,
  CrmRepository repo, {
  required String id,
  required String stageId,
  String? lostReasonId,
}) async {
  try {
    await repo.move(id: id, stageId: stageId, lostReasonId: lostReasonId);
    return true;
  } on ApiError catch (error) {
    if (error.code != 'stage_tasks_pending' || !context.mounted) rethrow;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _PendingTasksDialog(error: error),
    );
    if (reason == null) return false;
    await repo.move(
      id: id,
      stageId: stageId,
      lostReasonId: lostReasonId,
      overrideReason: reason,
    );
    return true;
  }
}

class _PendingTasksDialog extends StatefulWidget {
  const _PendingTasksDialog({required this.error});

  final ApiError error;

  @override
  State<_PendingTasksDialog> createState() => _PendingTasksDialogState();
}

class _PendingTasksDialogState extends State<_PendingTasksDialog> {
  final _reason = TextEditingController();

  bool get _valid => _reason.text.trim().length >= 5;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tasks = widget.error.pendingTasks;
    return AlertDialog(
      title: const Text('Hay tareas sin cerrar en esta etapa'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.error.message),
              const SizedBox(height: 12),
              for (final task in tasks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2, right: 8),
                        child: Icon(Icons.radio_button_unchecked, size: 14),
                      ),
                      Expanded(child: Text(task)),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              TextField(
                controller: _reason,
                onChanged: (_) => setState(() {}),
                minLines: 2,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Motivo para avanzar igual',
                  helperText: 'Queda registrado en el historial.',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Volver y cerrar tareas'),
        ),
        FilledButton(
          onPressed: _valid
              ? () => Navigator.pop(context, _reason.text.trim())
              : null,
          child: const Text('Avanzar igual'),
        ),
      ],
    );
  }
}
