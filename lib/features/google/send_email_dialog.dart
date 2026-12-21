import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/sales_routes.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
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

/// «Revisar y enviar» de una ruta de venta: el borrador viene armado, el
/// ejecutivo lo ajusta y sale desde su Gmail. Devuelve `true` si se envió.
Future<bool?> showRouteEmailDialog(
  BuildContext context, {
  required RouteEmailDraft draft,
}) => showDialog<bool>(
  context: context,
  builder: (_) => _SendEmailDialog(
    leadId: '',
    name: draft.recipient.isEmpty ? 'el contacto' : draft.recipient,
    email: draft.recipient,
    routeDraft: draft,
  ),
);

class _SendEmailDialog extends ConsumerStatefulWidget {
  const _SendEmailDialog({
    required this.leadId,
    required this.name,
    this.email,
    this.routeDraft,
  });

  final String leadId;
  final String name;
  final String? email;
  final RouteEmailDraft? routeDraft;

  @override
  ConsumerState<_SendEmailDialog> createState() => _SendEmailDialogState();
}

class _SendEmailDialogState extends ConsumerState<_SendEmailDialog> {
  late final _to = TextEditingController(text: widget.email);
  late final _subject = TextEditingController(text: widget.routeDraft?.subject);
  late final _body = TextEditingController(text: widget.routeDraft?.body);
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
      final draft = widget.routeDraft;
      if (draft != null) {
        await ref
            .read(crmRepositoryProvider)
            .sendRouteEmail(
              draft.runId,
              to: _to.text.trim(),
              subject: _subject.text.trim(),
              body: _body.text.trim(),
            );
      } else {
        await ref
            .read(googleRepositoryProvider)
            .sendLeadEmail(
              leadId: widget.leadId,
              to: _to.text.trim(),
              subject: _subject.text.trim(),
              body: _body.text.trim(),
            );
      }
      if (mounted) Navigator.pop(context, true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _needsConnect =
            error is ApiError &&
            (error.statusCode == 409 || error.code == 'google_not_connected');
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
    final google = ref.watch(googleStatusProvider).value;
    // Sin cuenta conectada ni forma de conectarla: no tiene sentido enviar.
    final blocked = google != null && !google.connected && !google.canConnect;
    final offerConnect =
        _needsConnect ||
        (google != null && !google.connected && google.canConnect);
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
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  widget.routeDraft == null
                      ? 'Sale desde tu Gmail y queda anotado en el prospecto.'
                      : 'Ruta «${widget.routeDraft!.routeName}». Sale desde '
                            'tu Gmail y la tarea queda hecha.',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              if (blocked) ...[
                const SizedBox(height: 10),
                const Text(
                  'Tu cuenta de Google todavía no está habilitada en Nereus. '
                  'Pídele al administrador que configure la conexión con '
                  'Google.',
                  style: TextStyle(color: NereusTokens.amber),
                ),
              ] else if (google != null && !google.connected) ...[
                const SizedBox(height: 10),
                const Text(
                  'Primero conecta tu cuenta de Google (también puedes '
                  'hacerlo desde Perfil).',
                  style: TextStyle(fontSize: 12),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: const TextStyle(color: NereusTokens.danger),
                ),
              ],
              if (offerConnect && !blocked)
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
          onPressed: _busy || blocked ? null : _send,
          icon: const Icon(Icons.send_rounded, size: 18),
          label: Text(_busy ? 'Enviando…' : 'Enviar'),
        ),
      ],
    );
  }
}
