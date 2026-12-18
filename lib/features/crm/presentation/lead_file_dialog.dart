import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/features/crm/domain/lead_records.dart';
import 'package:nereus_app/features/crm/providers/crm_refresh.dart';
import 'package:nereus_app/features/crm/providers/lead_records_providers.dart';

typedef PickedLeadFile = ({String name, Uint8List bytes});

/// Se reemplaza en las pruebas.
final leadFilePickerProvider = Provider<Future<PickedLeadFile?> Function()>(
  (ref) => () async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: leadFileExtensions,
      withData: true,
    );
    final file = picked?.files.firstOrNull;
    final bytes = file?.bytes;
    if (file == null || bytes == null) return null;
    return (name: file.name, bytes: bytes);
  },
);

/// Etiquetas propuestas además de las ya usadas.
const _defaultTags = ['cotización', 'plano', 'foto', 'contrato', 'informe'];

/// Sube un archivo a [parent], o edita [file] (nombre, descripción, etiquetas).
Future<void> showLeadFileDialog(
  BuildContext context, {
  LeadFileParent? parent,
  LeadFileItem? file,
}) {
  assert(parent != null || file != null, 'falta destino o archivo');
  return showDialog<void>(
    context: context,
    builder: (context) => _FileDialog(parent: parent, file: file),
  );
}

class _FileDialog extends ConsumerStatefulWidget {
  const _FileDialog({this.parent, this.file});

  final LeadFileParent? parent;
  final LeadFileItem? file;

  @override
  ConsumerState<_FileDialog> createState() => _FileDialogState();
}

class _FileDialogState extends ConsumerState<_FileDialog> {
  late final _name = TextEditingController(text: widget.file?.name);
  late final _description = TextEditingController(
    text: widget.file?.description,
  );
  final _tag = TextEditingController();
  late final _tags = <String>[...?widget.file?.tags];
  PickedLeadFile? _picked;
  String? _problem;
  var _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _tag.dispose();
    super.dispose();
  }

  void _addTag(String raw) {
    final tag = raw.replaceAll(',', ' ').trim().toLowerCase();
    setState(() {
      if (tag.isNotEmpty && !_tags.contains(tag)) _tags.add(tag);
      _tag.clear();
    });
  }

  Future<void> _pick() async {
    try {
      final picked = await ref.read(leadFilePickerProvider)();
      if (picked == null || !mounted) return;
      final problem = leadFileProblem(picked.name, picked.bytes.length);
      setState(() {
        _problem = problem;
        _picked = problem == null ? picked : null;
      });
    } on Object catch (error) {
      if (mounted) setState(() => _problem = userFacingErrorMessage(error));
    }
  }

  Future<void> _save() async {
    if (_tag.text.trim().isNotEmpty) _addTag(_tag.text);
    final file = widget.file;
    final picked = _picked;
    if (file == null && picked == null) {
      setState(() => _problem = 'Elige un archivo.');
      return;
    }
    if (file != null && _name.text.trim().isEmpty) {
      setState(() => _problem = 'El nombre no puede quedar vacío.');
      return;
    }
    setState(() {
      _saving = true;
      _problem = null;
    });
    try {
      final repo = ref.read(leadRecordsRepositoryProvider);
      if (file != null) {
        await repo.updateFile(
          file,
          name: _name.text.trim(),
          description: _description.text.trim(),
          tags: _tags,
        );
      } else {
        await repo.uploadFile(
          widget.parent!,
          bytes: picked!.bytes,
          filename: picked.name,
          name: _name.text.trim(),
          description: _description.text.trim(),
          tags: _tags,
        );
      }
      if (!mounted) return;
      refreshCrm(ref);
      Navigator.pop(context);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _problem = userFacingErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.file != null;
    final used = ref.watch(leadFileTagsProvider).value ?? const [];
    final suggestions = {
      for (final entry in used.take(8)) entry.tag,
      ..._defaultTags,
    }.where((tag) => !_tags.contains(tag)).take(10);
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(editing ? 'Editar archivo' : 'Subir archivo'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!editing) ...[
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _pick,
                    icon: const Icon(Icons.attach_file, size: 16),
                    label: Text(_picked?.name ?? 'Elegir archivo'),
                  ),
                  Text(
                    'PDF, imagen o documento Office. Máximo 10 MB.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                TextField(
                  controller: _name,
                  decoration: InputDecoration(
                    labelText: editing ? 'Nombre' : 'Nombre (opcional)',
                  ),
                ),
                TextField(
                  controller: _description,
                  decoration: const InputDecoration(labelText: 'Descripción'),
                ),
                TextField(
                  controller: _tag,
                  onSubmitted: _addTag,
                  decoration: InputDecoration(
                    labelText: 'Etiquetas',
                    suffixIcon: IconButton(
                      tooltip: 'Agregar etiqueta',
                      icon: const Icon(Icons.add, size: 18),
                      onPressed: () => _addTag(_tag.text),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tag in _tags)
                      InputChip(
                        label: Text(tag),
                        onDeleted: () => setState(() => _tags.remove(tag)),
                      ),
                    for (final tag in suggestions)
                      ActionChip(
                        avatar: const Icon(Icons.add, size: 14),
                        label: Text(tag),
                        onPressed: () => _addTag(tag),
                      ),
                  ],
                ),
                if (_problem != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _problem!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(
              _saving
                  ? 'Guardando...'
                  : editing
                  ? 'Guardar'
                  : 'Subir',
            ),
          ),
        ],
      ),
    );
  }
}
