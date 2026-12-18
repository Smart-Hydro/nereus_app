import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/core/widgets/form_fields.dart';
import 'package:nereus_app/features/crm/presentation/name_dialog.dart';
import 'package:nereus_app/features/catalog/domain/journey_models.dart';
import 'package:nereus_app/features/catalog/providers/journey_providers.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/deal_tasks.dart';
import 'package:nereus_app/features/crm/presentation/deal_task_detail.dart';
import 'package:nereus_app/features/crm/presentation/follow_ups_panel.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/deal_task_providers.dart';

/// Crea o edita una tarea de la oportunidad: tipo, qué hay que hacer,
/// responsable, prioridad y fecha.
class DealTaskForm extends ConsumerStatefulWidget {
  const DealTaskForm({
    super.key,
    required this.opportunityId,
    this.initial,
    this.status = 'todo',
  });

  final String opportunityId;
  final FollowUpItem? initial;
  final String status;

  @override
  ConsumerState<DealTaskForm> createState() => _DealTaskFormState();
}

class _DealTaskFormState extends ConsumerState<DealTaskForm> {
  late final _description = TextEditingController(
    text: widget.initial?.description,
  );
  late var _type = widget.initial?.activityType ?? 'TASK';
  late final _notes = TextEditingController(
    text: widget.initial?.completionNote,
  );
  late var _priority = widget.initial?.priority ?? 'normal';
  late String? _assignee = widget.initial?.assignedToId;
  late DateTime? _when = widget.initial?.scheduledAt?.toLocal();
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _description.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// Crea un tipo propio desde el mismo formulario y lo deja elegido.
  Future<void> _createType() async {
    final name = await showNameDialog(
      context,
      title: 'Nuevo tipo de tarea',
      label: 'Nombre',
      hint: 'Ej. Terreno con cliente, Cobranza…',
      confirm: 'Crear',
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    try {
      await ref.read(crmRepositoryProvider).saveTaskType(label: name.trim());
      ref.invalidate(taskTypesProvider);
      final types = await ref.read(taskTypesProvider.future);
      final created = types
          .where((t) => t.custom && t.label == name.trim())
          .firstOrNull;
      if (created != null && mounted) setState(() => _type = created.key);
    } on Object catch (error) {
      if (mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: _when ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 730)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_when ?? DateTime(0, 1, 1, 9)),
    );
    if (time == null || !mounted) return;
    setState(
      () => _when = DateTime(
        day.year,
        day.month,
        day.day,
        time.hour,
        time.minute,
      ),
    );
  }

  Future<void> _save() async {
    final text = _description.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Escribe qué hay que hacer.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final repo = ref.read(crmRepositoryProvider);
    try {
      final initial = widget.initial;
      if (initial == null) {
        await repo.createActivity(
          opportunityId: widget.opportunityId,
          activityType: _type,
          description: text,
          scheduledAt: _when,
          assignedToId: _assignee,
          priority: _priority,
          status: widget.status,
        );
      } else {
        await repo.updateActivity(initial.id, {
          'activity_type': _type,
          'description': text,
          'priority': _priority,
          'completion_note': _notes.text.trim(),
          if (_assignee != null) 'assigned_to': _assignee,
          'start_at': _when?.toUtc().toIso8601String(),
        });
      }
      if (mounted) Navigator.pop(context, true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = userFacingErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final types = ref.watch(taskTypesProvider).value ?? const <TaskTypeItem>[];
    final members = [
      for (final m
          in ref.watch(branchMembersProvider).value ?? const <BranchMember>[])
        if (m.isActive && (m.userId ?? '').isNotEmpty) m,
    ];
    final when = _when;
    return FormPad(
      busy: _busy,
      error: _error,
      onSubmit: _save,
      submitLabel: widget.initial == null ? 'Crear tarea' : 'Guardar',
      children: [
        TextField(
          controller: _description,
          autofocus: widget.initial == null,
          decoration: const InputDecoration(labelText: 'Qué hay que hacer'),
          maxLines: 3,
        ),
        DropdownButtonFormField<String>(
          isExpanded: true,
          // This Flutter SDK still reads `value` on DropdownButtonFormField.
          // ignore: deprecated_member_use
          value: types.any((t) => t.key == _type) ? _type : null,
          decoration: const InputDecoration(labelText: 'Tipo de tarea'),
          items: [
            for (final t in types)
              if (offeredTaskType(t) || t.key == _type)
                DropdownMenuItem(
                  value: t.key,
                  child: Text(
                    t.points > 0 ? '${t.label} · ${t.points} pts' : t.label,
                  ),
                ),
          ],
          onChanged: (v) => setState(() => _type = v ?? _type),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _createType,
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Crear nuevo tipo'),
          ),
        ),
        DropdownButtonFormField<String?>(
          isExpanded: true,
          // This Flutter SDK still reads `value` on DropdownButtonFormField.
          // ignore: deprecated_member_use
          value: members.any((m) => m.userId == _assignee) ? _assignee : null,
          decoration: const InputDecoration(labelText: 'Responsable'),
          items: [
            const DropdownMenuItem(value: null, child: Text('Yo')),
            for (final m in members)
              DropdownMenuItem(
                value: m.userId,
                child: Text(m.userName ?? m.userEmail ?? m.userId!),
              ),
          ],
          onChanged: (v) => setState(() => _assignee = v),
        ),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [
            for (final e in taskPriorities.entries)
              ButtonSegment(value: e.key, label: Text(e.value)),
          ],
          selected: {_priority},
          onSelectionChanged: (s) => setState(() => _priority = s.first),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Fecha límite'),
          subtitle: Text(
            when == null ? 'Sin fecha' : followUpWhen(when, null),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (when != null)
                IconButton(
                  tooltip: 'Quitar fecha',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => setState(() => _when = null),
                ),
              const Icon(Icons.event),
            ],
          ),
          onTap: _pickDate,
        ),
        if (widget.initial != null) ...[
          TextField(
            controller: _notes,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Notas y avance',
              hintText: 'Qué se ha hecho, qué falta, acuerdos…',
            ),
          ),
          Text(
            'Recursos adjuntos',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          TaskEvidence(task: widget.initial!, canEdit: true),
        ],
      ],
    );
  }
}
