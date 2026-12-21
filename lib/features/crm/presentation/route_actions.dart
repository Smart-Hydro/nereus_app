import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/sales_routes.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/crm_refresh.dart';
import 'package:nereus_app/features/google/google_connect.dart';
import 'package:nereus_app/features/google/send_email_dialog.dart';
import 'package:url_launcher/url_launcher.dart';

/// Acciones de rutas que el vendedor confirma con un clic: reunión con Meet,
/// correo, WhatsApp, llamada, nota en Keep y tareas.

IconData routeStepIcon(String stepType) => switch (stepType) {
  'CALL' => Icons.call_outlined,
  'EMAIL' => Icons.mail_outline,
  'WHATSAPP' => Icons.chat_outlined,
  'MEETING' => Icons.video_call_outlined,
  'KEEP' => Icons.sticky_note_2_outlined,
  _ => Icons.task_alt,
};

/// Texto del botón principal de cada acción.
String routeActionLabel(String stepType) => switch (stepType) {
  'EMAIL' => 'Revisar y enviar',
  'MEETING' => 'Agendar',
  'WHATSAPP' => 'Escribir',
  'CALL' => 'Llamar',
  'KEEP' => 'Crear nota',
  _ => 'Hecho',
};

/// Teléfono chileno a formato wa.me (solo dígitos, con 56).
String whatsappNumber(String phone) {
  var digits = phone.replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('00')) digits = digits.substring(2);
  if (digits.length == 9 && digits.startsWith('9')) digits = '56$digits';
  return digits;
}

Uri whatsappUri(String phone, String text) => Uri.https(
  'wa.me',
  '/${whatsappNumber(phone)}',
  {if (text.isNotEmpty) 'text': text},
);

Future<void> _open(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

bool _isGoogleConflict(Object error) =>
    error is ApiError &&
    (error.code == 'google_not_connected' ||
        error.code == 'google_not_configured');

/// Hace la acción [run]. Devuelve true si quedó hecha (hay que recargar).
Future<bool> runRouteAction(
  BuildContext context, {
  required SalesRouteRun run,
  required String routeName,
  required RouteContact contact,
}) async {
  switch (run.stepType) {
    case 'EMAIL':
      final sent = await showRouteEmailDialog(
        context,
        draft: RouteEmailDraft(
          runId: run.id,
          routeName: routeName,
          status: run.status,
          recipient: run.recipient.isNotEmpty ? run.recipient : contact.email,
          subject: run.subject,
          body: run.body,
        ),
      );
      return sent ?? false;
    case 'MEETING':
      final result = await showDialog<MeetingResult>(
        context: context,
        builder: (_) => MeetingDialog(
          title: run.title,
          minutes: run.durationMinutes,
          withMeet: run.withMeet,
          attendees: [if (contact.email.isNotEmpty) contact.email],
          description: run.body,
          runId: run.id,
        ),
      );
      if (result == null) return false;
      if (context.mounted) await showMeetingDone(context, result);
      return true;
    default:
      final done = await showDialog<bool>(
        context: context,
        builder: (_) => _RouteActionDialog(run: run, contact: contact),
      );
      return done ?? false;
  }
}

/// Omite la acción (con motivo opcional).
Future<bool> skipRouteAction(
  BuildContext context,
  WidgetRef ref,
  SalesRouteRun run,
) async {
  final reason = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Omitir acción'),
      content: TextField(
        controller: reason,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Motivo (opcional)'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Omitir'),
        ),
      ],
    ),
  );
  final text = reason.text.trim();
  reason.dispose();
  if (!(ok ?? false)) return false;
  try {
    await ref.read(crmRepositoryProvider).skipRouteRun(run.id, reason: text);
    return true;
  } on Object catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(userFacingErrorMessage(error))));
    }
    return false;
  }
}

/// Agenda una reunión con Meet fuera de una ruta (desde la ficha).
Future<MeetingResult?> showScheduleMeetingDialog(
  BuildContext context, {
  String? leadId,
  String? opportunityId,
  required String title,
  String? email,
}) async {
  final result = await showDialog<MeetingResult>(
    context: context,
    builder: (_) => MeetingDialog(
      title: title,
      attendees: [if ((email ?? '').isNotEmpty) email!],
      leadId: leadId,
      opportunityId: opportunityId,
    ),
  );
  if (result != null && context.mounted) {
    await showMeetingDone(context, result);
  }
  return result;
}

/// Confirmación con el link de Meet para copiar o abrir.
Future<void> showMeetingDone(BuildContext context, MeetingResult result) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      icon: const Icon(Icons.event_available, size: 32),
      title: const Text('Reunión agendada'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              if (result.start != null) NereusFormat.date(result.start),
              'Quedó en tu Google Calendar y se envió la invitación.',
            ].join(' · '),
          ),
          if (result.meetUrl.isNotEmpty) ...[
            const SizedBox(height: 12),
            SelectableText(
              result.meetUrl,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ],
      ),
      actions: [
        if (result.eventUrl.isNotEmpty)
          TextButton(
            onPressed: () => _open(Uri.parse(result.eventUrl)),
            child: const Text('Ver en Calendar'),
          ),
        if (result.meetUrl.isNotEmpty) ...[
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: result.meetUrl));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Link de Meet copiado.')),
                );
              }
            },
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Copiar link'),
          ),
          FilledButton.icon(
            onPressed: () => _open(Uri.parse(result.meetUrl)),
            icon: const Icon(Icons.videocam_outlined, size: 18),
            label: const Text('Abrir Meet'),
          ),
        ] else
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Listo'),
          ),
      ],
    ),
  );
}

/// Fecha, hora, duración, invitados y Meet. Con [runId] completa la acción de
/// la ruta; si no, agenda directo para el prospecto u oportunidad.
class MeetingDialog extends ConsumerStatefulWidget {
  const MeetingDialog({
    super.key,
    required this.title,
    this.minutes = 30,
    this.withMeet = true,
    this.attendees = const [],
    this.description = '',
    this.runId,
    this.leadId,
    this.opportunityId,
    this.now,
  });

  final String title;
  final int minutes;
  final bool withMeet;
  final List<String> attendees;
  final String description;
  final String? runId;
  final String? leadId;
  final String? opportunityId;

  /// Para pruebas.
  final DateTime? now;

  @override
  ConsumerState<MeetingDialog> createState() => _MeetingDialogState();
}

const _durations = [15, 30, 45, 60, 90, 120];

class _MeetingDialogState extends ConsumerState<MeetingDialog> {
  late final _title = TextEditingController(text: widget.title);
  late final _attendees = TextEditingController(
    text: widget.attendees.join(', '),
  );
  late final _description = TextEditingController(text: widget.description);
  late DateTime _start = _defaultStart(widget.now ?? DateTime.now());
  late int _minutes = _durations.contains(widget.minutes) ? widget.minutes : 30;
  late bool _withMeet = widget.withMeet;
  bool _busy = false;
  bool _needsConnect = false;
  String? _error;

  /// Mañana a las 10:00 (o la próxima hora en punto si es temprano hoy).
  static DateTime _defaultStart(DateTime now) {
    final next = DateTime(now.year, now.month, now.day, now.hour + 1);
    if (next.hour >= 9 && next.hour <= 17) return next;
    return DateTime(now.year, now.month, now.day + 1, 10);
  }

  @override
  void dispose() {
    _title.dispose();
    _attendees.dispose();
    _description.dispose();
    super.dispose();
  }

  List<String> get _emails => [
    for (final part in _attendees.text.split(RegExp(r'[,;\s]+')))
      if (part.contains('@')) part.trim(),
  ];

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null) return;
    setState(
      () => _start = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _start.hour,
        _start.minute,
      ),
    );
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_start),
    );
    if (picked == null) return;
    setState(
      () => _start = DateTime(
        _start.year,
        _start.month,
        _start.day,
        picked.hour,
        picked.minute,
      ),
    );
  }

  Future<void> _submit() async {
    if (_title.text.trim().isEmpty) {
      setState(() => _error = 'Ponle un título a la reunión.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _needsConnect = false;
    });
    final repo = ref.read(crmRepositoryProvider);
    try {
      final MeetingResult result;
      if (widget.runId case final runId?) {
        final run = await repo.completeRouteRun(runId, {
          'title': _title.text.trim(),
          'start': _start.toUtc().toIso8601String(),
          'minutes': _minutes,
          'attendees': _emails,
          'with_meet': _withMeet,
          'description': _description.text.trim(),
        });
        result = MeetingResult(
          meetUrl: run.meetUrl,
          eventUrl: run.eventUrl,
          start: _start,
        );
      } else {
        result = await repo.scheduleMeeting(
          leadId: widget.leadId,
          opportunityId: widget.opportunityId,
          title: _title.text.trim(),
          start: _start,
          minutes: _minutes,
          attendees: _emails,
          withMeet: _withMeet,
          description: _description.text.trim(),
        );
      }
      refreshCrm(ref);
      if (mounted) Navigator.pop(context, result);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _needsConnect = _isGoogleConflict(error);
        _error = userFacingErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final time = TimeOfDay.fromDateTime(_start).format(context);
    return AlertDialog(
      title: const Text('Agendar reunión'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              TextField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Título'),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _pickDate,
                    icon: const Icon(Icons.calendar_today_outlined, size: 16),
                    label: Text(NereusFormat.dateOf(_start)),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _pickTime,
                    icon: const Icon(Icons.schedule, size: 16),
                    label: Text(time),
                  ),
                  SizedBox(
                    width: 130,
                    child: DropdownButtonFormField<int>(
                      initialValue: _minutes,
                      decoration: const InputDecoration(labelText: 'Duración'),
                      items: [
                        for (final m in _durations)
                          DropdownMenuItem(value: m, child: Text('$m min')),
                      ],
                      onChanged: (v) => setState(() => _minutes = v ?? 30),
                    ),
                  ),
                ],
              ),
              TextField(
                controller: _attendees,
                decoration: const InputDecoration(
                  labelText: 'Invitados (correos separados por coma)',
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _withMeet,
                onChanged: (v) => setState(() => _withMeet = v),
                title: const Text('Con link de Google Meet'),
              ),
              TextField(
                controller: _description,
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Descripción (opcional)',
                  alignLabelWithHint: true,
                ),
              ),
              const Text(
                'Se crea en tu Google Calendar y les llega la invitación a '
                'los invitados.',
                style: TextStyle(fontSize: 12),
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: const TextStyle(color: NereusTokens.danger),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        if (_needsConnect)
          OutlinedButton(
            onPressed: () => startGoogleConnect(ref),
            child: const Text('Conectar Google'),
          ),
        FilledButton.icon(
          onPressed: _busy ? null : _submit,
          icon: const Icon(Icons.event_available, size: 18),
          label: Text(_busy ? 'Agendando…' : 'Agendar'),
        ),
      ],
    );
  }
}

/// Llamada, WhatsApp, tarea o nota en Keep: abre lo que corresponda y queda
/// hecha con un comentario.
class _RouteActionDialog extends ConsumerStatefulWidget {
  const _RouteActionDialog({required this.run, required this.contact});

  final SalesRouteRun run;
  final RouteContact contact;

  @override
  ConsumerState<_RouteActionDialog> createState() => _RouteActionDialogState();
}

class _RouteActionDialogState extends ConsumerState<_RouteActionDialog> {
  late final _text = TextEditingController(text: widget.run.body);
  late final _noteTitle = TextEditingController(text: widget.run.title);
  final _result = TextEditingController();
  bool _busy = false;
  bool _keepUnavailable = false;
  String? _error;

  SalesRouteRun get run => widget.run;
  bool get _isKeep => run.stepType == 'KEEP';

  @override
  void dispose() {
    _text.dispose();
    _noteTitle.dispose();
    _result.dispose();
    super.dispose();
  }

  Future<void> _done({bool local = false}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final saved = await ref.read(crmRepositoryProvider).completeRouteRun(
        run.id,
        {
          if (_isKeep) ...{
            'title': _noteTitle.text.trim(),
            'body': _text.text.trim(),
            'local': local,
          } else
            'result': _result.text.trim(),
        },
      );
      refreshCrm(ref);
      if (!mounted) return;
      if (saved.externalUrl.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Nota creada en Google Keep.'),
            action: SnackBarAction(
              label: 'Abrir',
              onPressed: () => _open(Uri.parse(saved.externalUrl)),
            ),
          ),
        );
      }
      Navigator.pop(context, true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _keepUnavailable =
            error is ApiError &&
            (error.code == 'keep_unavailable' || _isGoogleConflict(error));
        _error = userFacingErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final contact = widget.contact;
    final phone = contact.phone;
    final type = routeStepTypes[run.stepType] ?? run.stepType;
    return AlertDialog(
      icon: Icon(routeStepIcon(run.stepType), size: 30),
      title: Text(run.title),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Text(
              [
                type,
                if (contact.name.isNotEmpty) contact.name,
                if (phone.isNotEmpty && !_isKeep) phone,
              ].join(' · '),
            ),
            if (_isKeep) ...[
              TextField(
                controller: _noteTitle,
                decoration: const InputDecoration(labelText: 'Título'),
              ),
              TextField(
                controller: _text,
                minLines: 3,
                maxLines: 8,
                decoration: const InputDecoration(
                  labelText: 'Nota',
                  alignLabelWithHint: true,
                ),
              ),
            ] else ...[
              if (run.stepType == 'WHATSAPP')
                TextField(
                  controller: _text,
                  minLines: 2,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: 'Mensaje',
                    alignLabelWithHint: true,
                  ),
                )
              else if (run.body.isNotEmpty)
                Text(run.body),
              if (run.stepType == 'WHATSAPP' || run.stepType == 'CALL')
                Align(
                  alignment: Alignment.centerLeft,
                  child: phone.isEmpty
                      ? const Text(
                          'El contacto no tiene teléfono.',
                          style: TextStyle(fontSize: 12.5),
                        )
                      : OutlinedButton.icon(
                          onPressed: () => _open(
                            run.stepType == 'CALL'
                                ? Uri(scheme: 'tel', path: phone)
                                : whatsappUri(phone, _text.text.trim()),
                          ),
                          icon: Icon(routeStepIcon(run.stepType), size: 18),
                          label: Text(
                            run.stepType == 'CALL'
                                ? 'Llamar a $phone'
                                : 'Abrir WhatsApp',
                          ),
                        ),
                ),
              TextField(
                controller: _result,
                minLines: 1,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: '¿Cómo te fue? (opcional)',
                ),
              ),
            ],
            if (_error != null)
              Text(
                _keepUnavailable && _isKeep
                    ? '$_error Puedes guardarla en Nereus.'
                    : _error!,
                style: const TextStyle(color: NereusTokens.danger),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        if (_isKeep)
          OutlinedButton(
            onPressed: _busy ? null : () => _done(local: true),
            child: const Text('Guardar en Nereus'),
          ),
        FilledButton(
          onPressed: _busy ? null : _done,
          child: Text(
            _busy
                ? 'Guardando…'
                : _isKeep
                ? 'Crear en Keep'
                : 'Marcar hecho',
          ),
        ),
      ],
    );
  }
}
