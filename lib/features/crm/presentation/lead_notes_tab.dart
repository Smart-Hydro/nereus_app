import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/widgets/async_body.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/crm/data/lead_records_repository.dart';
import 'package:nereus_app/features/crm/domain/lead_records.dart';
import 'package:nereus_app/features/crm/presentation/lead_file_tile.dart';
import 'package:nereus_app/features/crm/presentation/lead_record_action.dart';
import 'package:nereus_app/features/crm/providers/lead_records_providers.dart';

/// Pestaña Notas de la ficha. Las fijadas van primero.
class LeadNotesTab extends ConsumerStatefulWidget {
  const LeadNotesTab({required this.leadId, required this.canWrite, super.key});

  final String leadId;
  final bool canWrite;

  @override
  ConsumerState<LeadNotesTab> createState() => _LeadNotesTabState();
}

class _LeadNotesTabState extends ConsumerState<LeadNotesTab> {
  final _text = TextEditingController();
  var _saving = false;
  var _keep = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final body = _text.text.trim();
    if (body.isEmpty || _saving) return;
    setState(() => _saving = true);
    final repo = ref.read(leadRecordsRepositoryProvider);
    KeepOutcome? keep;
    final saved = await runLeadRecordAction(context, ref, () async {
      if (_keep) {
        keep = await repo.createNoteWithKeep(widget.leadId, body);
      } else {
        await repo.createNote(widget.leadId, body);
      }
    });
    if (!mounted) return;
    if (saved) {
      _text.clear();
      final result = keep;
      if (result != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.created
                  ? 'Nota guardada en Nereus y en Google Keep.'
                  : 'Nota guardada en Nereus. Keep: '
                        '${result.error.isEmpty ? 'no está disponible.' : result.error}',
            ),
          ),
        );
      }
    }
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final notes = ref.watch(leadNotesProvider(widget.leadId));
    final items = notes.value ?? const <LeadNoteItem>[];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        if (widget.canWrite) ...[
          TextField(
            controller: _text,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(labelText: 'Nueva nota'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text('También guardar en Google Keep'),
                  value: _keep,
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _keep = value ?? false),
                ),
              ),
              FilledButton(
                onPressed: _saving ? null : _create,
                child: Text(_saving ? 'Guardando...' : 'Guardar nota'),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        if (items.isEmpty)
          SizedBox(
            height: 240,
            child: AsyncBody(
              isLoading: notes.isLoading,
              hasError: notes.hasError,
              isEmpty: true,
              errorMessage: notes.error == null
                  ? ''
                  : userFacingErrorMessage(notes.error!),
              isNetworkError:
                  notes.error != null && isNetworkFailure(notes.error!),
              emptyMessage: 'Todavía no hay notas.',
              onRetry: () => ref.invalidate(leadNotesProvider(widget.leadId)),
              child: const SizedBox.shrink(),
            ),
          ),
        for (final note in items)
          _NoteCard(
            key: ValueKey(note.id),
            leadId: widget.leadId,
            note: note,
            canWrite: widget.canWrite,
          ),
      ],
    );
  }
}

class _NoteCard extends ConsumerWidget {
  const _NoteCard({
    required this.leadId,
    required this.note,
    required this.canWrite,
    super.key,
  });

  final String leadId;
  final LeadNoteItem note;
  final bool canWrite;

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final body = await showDialog<String>(
      context: context,
      builder: (context) => _EditNoteDialog(body: note.body),
    );
    if (body == null || !context.mounted) return;
    await runLeadRecordAction(
      context,
      ref,
      () => ref
          .read(leadRecordsRepositoryProvider)
          .updateNote(leadId, note.id, body: body),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await confirmAction(
      context,
      title: 'Borrar nota',
      message: '¿Borrar esta nota?',
      confirmLabel: 'Borrar',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await runLeadRecordAction(
      context,
      ref,
      () => ref.read(leadRecordsRepositoryProvider).deleteNote(leadId, note.id),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manage = canWrite && canManageLeadRecord(ref, note.authorId);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    [
                      if (note.pinned) 'Fijada',
                      if (note.authorName.isNotEmpty) note.authorName,
                      if (note.created != null)
                        NereusFormat.dateTime(note.created),
                    ].join(' · '),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                // Editar o borrar (y fijar) solo autor o líder, como el API.
                if (manage) ...[
                  IconButton(
                    tooltip: note.pinned ? 'Desfijar' : 'Fijar',
                    icon: Icon(
                      note.pinned ? Icons.push_pin : Icons.push_pin_outlined,
                      size: 18,
                    ),
                    onPressed: () => runLeadRecordAction(
                      context,
                      ref,
                      () => ref
                          .read(leadRecordsRepositoryProvider)
                          .updateNote(leadId, note.id, pinned: !note.pinned),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Editar nota',
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    onPressed: () => _edit(context, ref),
                  ),
                  IconButton(
                    tooltip: 'Borrar nota',
                    icon: const Icon(Icons.delete_outline, size: 18),
                    onPressed: () => _delete(context, ref),
                  ),
                ],
              ],
            ),
            Text(note.body),
            LeadFilesSection(
              parent: (leadId: leadId, requirementId: null, noteId: note.id),
              canWrite: canWrite,
            ),
          ],
        ),
      ),
    );
  }
}

class _EditNoteDialog extends StatefulWidget {
  const _EditNoteDialog({required this.body});

  final String body;

  @override
  State<_EditNoteDialog> createState() => _EditNoteDialogState();
}

class _EditNoteDialogState extends State<_EditNoteDialog> {
  late final _text = TextEditingController(text: widget.body);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Editar nota'),
      content: SizedBox(
        width: 420,
        child: TextField(controller: _text, minLines: 3, maxLines: 8),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            final body = _text.text.trim();
            if (body.isNotEmpty) Navigator.pop(context, body);
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
