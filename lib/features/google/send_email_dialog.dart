import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/google/google_connect.dart';
import 'package:nereus_app/features/google/google_repository.dart';

/// Escribe y envía un correo al prospecto desde el Gmail del usuario.
/// Devuelve `true` si se envió.
Future<bool?> showSendEmailDialog(
  BuildContext context, {
  required String leadId,
  required String leadName,
  String? email,
}) => showDialog<bool>(
  context: context,
  builder: (_) =>
      _SendEmailDialog(leadId: leadId, name: leadName, email: email),
);

class _SendEmailDialog extends ConsumerStatefulWidget {
  const _SendEmailDialog({
    required this.leadId,
    required this.name,
    this.email,
  });

  final String leadId;
  final String name;
  final String? email;

  @override
  ConsumerState<_SendEmailDialog> createState() => _SendEmailDialogState();
}

class _SendEmailDialogState extends ConsumerState<_SendEmailDialog> {
  late final _to = TextEditingController(text: widget.email);
  final _subject = TextEditingController();
  final _body = TextEditingController();
  bool _busy = false;
  bool _needsConnect = false;
  String? _error;

  @override
  void dispose() {
    _to.dispose();
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_to.text.trim().isEmpty ||
        _subject.text.trim().isEmpty ||
        _body.text.trim().isEmpty) {
      setState(() => _error = 'Completa destinatario, asunto y mensaje.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(googleRepositoryProvider)
          .sendLeadEmail(
            leadId: widget.leadId,
            to: _to.text.trim(),
            subject: _subject.text.trim(),
            body: _body.text.trim(),
          );
      if (mounted) Navigator.pop(context, true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _needsConnect = error is ApiError && error.statusCode == 409;
        _error = error is ApiError
            ? error.message
            : 'No pudimos enviar el correo.';
      });
    }
  }

  Future<void> _connect() async {
    try {
      await startGoogleConnect(ref);
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _error = error is ApiError
              ? error.message
              : 'No pudimos abrir Google.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Correo a ${widget.name}'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _to,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Para'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _subject,
                decoration: const InputDecoration(labelText: 'Asunto'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _body,
                minLines: 6,
                maxLines: 12,
                decoration: const InputDecoration(
                  labelText: 'Mensaje',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 8),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Sale desde tu Gmail y queda anotado en el prospecto.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: const TextStyle(color: NereusTokens.danger),
                ),
              ],
              if (_needsConnect)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _connect,
                    icon: const Icon(Icons.link, size: 18),
                    label: const Text('Conectar mi cuenta de Google'),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _busy ? null : _send,
          icon: const Icon(Icons.send_rounded, size: 18),
          label: Text(_busy ? 'Enviando…' : 'Enviar'),
        ),
      ],
    );
  }
}
