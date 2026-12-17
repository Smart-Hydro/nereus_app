import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_records.dart';
import 'package:nereus_app/features/crm/domain/quote_file.dart';
import 'package:nereus_app/features/crm/presentation/lead_file_dialog.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/deal_task_providers.dart';

/// Cierra una tarea: pide la evidencia (nota y archivos) y la marca como hecha.
/// Devuelve true si se completó.
Future<bool> completeTaskWithEvidence(
  BuildContext context,
  FollowUpItem task,
) async {
  final done = await showDialog<bool>(
    context: context,
    builder: (_) => _CompleteDialog(task: task),
  );
  return done ?? false;
}

class _CompleteDialog extends ConsumerStatefulWidget {
  const _CompleteDialog({required this.task});

  final FollowUpItem task;

  @override
  ConsumerState<_CompleteDialog> createState() => _CompleteDialogState();
}

class _CompleteDialogState extends ConsumerState<_CompleteDialog> {
  late final _note = TextEditingController(text: widget.task.completionNote);
  final _files = <PickedLeadFile>[];
  String? _problem;
  var _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final picked = await ref.read(leadFilePickerProvider)();
      if (picked == null || !mounted) return;
      final problem = leadFileProblem(picked.name, picked.bytes.length);
      setState(() {
        _problem = problem;
        if (problem == null) _files.add(picked);
      });
    } on Object catch (error) {
      if (mounted) setState(() => _problem = userFacingErrorMessage(error));
    }
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    final repo = ref.read(crmRepositoryProvider);
    try {
      await repo.completeActivity(widget.task.id, note: _note.text);
      for (final file in _files) {
        await repo.uploadActivityFile(
          widget.task.id,
          name: file.name,
          bytes: file.bytes,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _problem = userFacingErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Completar tarea'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.task.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Evidencia o resultado (opcional)',
                hintText: 'Qué se hizo, qué se acordó…',
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final f in _files)
                  InputChip(
                    avatar: const Icon(Icons.attach_file, size: 16),
                    label: Text(f.name),
                    onDeleted: () => setState(() => _files.remove(f)),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.add, size: 16),
                  label: const Text('Adjuntar archivo'),
                  onPressed: _busy ? null : _pick,
                ),
              ],
            ),
            if (_problem != null) ...[
              const SizedBox(height: 8),
              Text(
                _problem!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Guardando...' : 'Marcar como hecha'),
        ),
      ],
    );
  }
}

/// Evidencia de una tarea hecha: la nota y sus archivos (descarga y borrado).
class TaskEvidence extends ConsumerWidget {
  const TaskEvidence({
    super.key,
    required this.task,
    this.onChanged,
    this.canEdit = false,
  });

  final FollowUpItem task;
  final VoidCallback? onChanged;

  /// Permite adjuntar archivos nuevos (tarea en curso o por hacer).
  final bool canEdit;

  Future<void> _attach(BuildContext context, WidgetRef ref) async {
    try {
      final picked = await ref.read(leadFilePickerProvider)();
      if (picked == null || !context.mounted) return;
      final problem = leadFileProblem(picked.name, picked.bytes.length);
      if (problem != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(problem)),
        );
        return;
      }
      await ref
          .read(crmRepositoryProvider)
          .uploadActivityFile(task.id, name: picked.name, bytes: picked.bytes);
      ref.invalidate(taskFilesProvider(task.id));
      onChanged?.call();
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _download(
    BuildContext context,
    WidgetRef ref,
    TaskFileItem file,
  ) async {
    try {
      final bytes = await ref
          .read(crmRepositoryProvider)
          .downloadActivityFile(task.id, file.id);
      if (kIsWeb) {
        saveQuoteBytes(
          filename: file.name,
          bytes: bytes,
          mime: file.contentType.isEmpty
              ? 'application/octet-stream'
              : file.contentType,
        );
      } else {
        await FilePicker.platform.saveFile(
          fileName: file.name,
          bytes: Uint8List.fromList(bytes),
        );
      }
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final files = ref.watch(taskFilesProvider(task.id)).value ?? const [];
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? NereusTokens.darkMuted : NereusTokens.inkMuted;
    if (!canEdit && task.completionNote.isEmpty && files.isEmpty) {
      return Text('Sin evidencia registrada.', style: TextStyle(color: muted));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!canEdit && task.completionNote.isNotEmpty)
          Text(task.completionNote),
        if (!canEdit && files.isNotEmpty) const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (canEdit)
              ActionChip(
                avatar: const Icon(Icons.attach_file, size: 16),
                label: const Text('Adjuntar archivo'),
                onPressed: () => _attach(context, ref),
              ),
            for (final f in files)
              InputChip(
                avatar: const Icon(Icons.attach_file, size: 16),
                label: Text('${f.name} · ${leadFileSize(f.sizeBytes)}'),
                onPressed: () => _download(context, ref, f),
                onDeleted: () async {
                  await ref
                      .read(crmRepositoryProvider)
                      .deleteActivityFile(task.id, f.id);
                  ref.invalidate(taskFilesProvider(task.id));
                  onChanged?.call();
                },
              ),
          ],
        ),
      ],
    );
  }
}

/// Al pasar una tarea a "En curso": nota de avance y recursos adjuntos.
/// Todo es opcional; "Omitir" la deja como está.
Future<void> showTaskProgress(
  BuildContext context,
  FollowUpItem task,
  Future<void> Function() onChanged,
) => showDialog<void>(
  context: context,
  builder: (_) => _ProgressDialog(task: task, onChanged: onChanged),
);

class _ProgressDialog extends ConsumerStatefulWidget {
  const _ProgressDialog({required this.task, required this.onChanged});

  final FollowUpItem task;
  final Future<void> Function() onChanged;

  @override
  ConsumerState<_ProgressDialog> createState() => _ProgressDialogState();
}

class _ProgressDialogState extends ConsumerState<_ProgressDialog> {
  late final _note = TextEditingController(text: widget.task.completionNote);
  var _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await ref.read(crmRepositoryProvider).updateActivity(widget.task.id, {
        'completion_note': _note.text.trim(),
      });
      await widget.onChanged();
      if (mounted) Navigator.pop(context);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      showFriendlyError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tarea en curso'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.task.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Notas y avance (opcional)',
                hintText: 'Qué se ha hecho, qué falta, acuerdos…',
              ),
            ),
            const SizedBox(height: 12),
            TaskEvidence(
              task: widget.task,
              canEdit: true,
              onChanged: widget.onChanged,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Omitir'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Guardando...' : 'Guardar'),
        ),
      ],
    );
  }
}
