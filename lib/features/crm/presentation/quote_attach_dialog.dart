import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

class QuoteAttachInput {
  const QuoteAttachInput({
    required this.name,
    required this.file,
    this.description,
  });

  final String name;
  final QuoteAttachFile file;
  final String? description;
}

class QuoteAttachFile {
  const QuoteAttachFile({required this.name, required this.bytes});

  final String name;
  final List<int> bytes;
}

typedef QuoteAttachFilePicker = Future<QuoteAttachFile?> Function();

Future<QuoteAttachFile?> pickQuoteAttachFile() async {
  final picked = await FilePicker.platform.pickFiles(
    withData: true,
    type: FileType.custom,
    allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
  );
  if (picked == null) return null;
  final file = picked.files.singleOrNull;
  final bytes = file?.bytes;
  final name = file?.name.trim() ?? '';
  final dot = name.lastIndexOf('.');
  final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  const allowed = {'pdf', 'jpg', 'jpeg', 'png'};
  if (file == null || bytes == null || !allowed.contains(ext)) {
    throw const FormatException('archivo');
  }
  return QuoteAttachFile(name: name, bytes: bytes);
}

Future<QuoteAttachInput?> askQuoteAttach(
  BuildContext context, {
  QuoteAttachFilePicker? pickFile,
}) {
  return showDialog<QuoteAttachInput>(
    context: context,
    builder: (context) => _QuoteAttachDialog(
      pickFile: pickFile ?? pickQuoteAttachFile,
    ),
  );
}

class _QuoteAttachDialog extends StatefulWidget {
  const _QuoteAttachDialog({required this.pickFile});

  final QuoteAttachFilePicker pickFile;

  @override
  State<_QuoteAttachDialog> createState() => _QuoteAttachDialogState();
}

class _QuoteAttachDialogState extends State<_QuoteAttachDialog> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  QuoteAttachFile? _file;
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _attach() async {
    setState(() => _busy = true);
    try {
      final file = await widget.pickFile();
      if (!mounted || file == null) return;
      setState(() {
        _file = file;
        _error = null;
        _busy = false;
        if (_name.text.trim().isEmpty) _name.text = file.name;
      });
    } on FormatException {
      if (!mounted) return;
      setState(() {
        _error = 'El archivo tiene que ser pdf, jpg o png.';
        _busy = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _error = 'No pudimos leer el archivo.';
        _busy = false;
      });
    }
  }

  void _save() {
    final file = _file;
    if (file == null) return;
    final name = _name.text.trim().isEmpty ? file.name : _name.text.trim();
    final description = _description.text.trim();
    Navigator.pop(
      context,
      QuoteAttachInput(
        name: name,
        file: file,
        description: description.isEmpty ? null : description,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Adjuntar a la cotización'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _description,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Descripción (opcional)',
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _busy ? null : _attach,
              icon: const Icon(Icons.attach_file, size: 16),
              label: Text(
                _file == null ? 'Adjuntar archivo' : 'Archivo: ${_file!.name}',
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _file == null ? null : _save,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
