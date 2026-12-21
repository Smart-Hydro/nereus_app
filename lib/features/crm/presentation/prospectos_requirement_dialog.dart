part of 'prospectos_screen.dart';

/// Reunión que se agenda sola al guardar la acción.
class _MeetingPlan {
  const _MeetingPlan({
    required this.start,
    required this.minutes,
    this.calendarId = '',
  });
  final DateTime start;
  final int minutes;

  /// Vacío: el calendario de prospectos del usuario (o el principal).
  final String calendarId;
}

/// Correo que sale solo al guardar la acción.
class _EmailPlan {
  const _EmailPlan({required this.subject, required this.body});
  final String subject;
  final String body;
}

/// Lo que el usuario registra al contactar un prospecto.
class _ContactInput {
  const _ContactInput({
    required this.channel,
    required this.withRequirement,
    required this.body,
    this.dueDate,
    this.assigneeId,
    this.priority = 'NORMAL',
    this.meeting,
    this.email,
    this.keep = false,
  });

  final String priority;

  final String channel;
  final bool withRequirement;

  /// Texto del requerimiento, o motivo si no hay requerimiento.
  final String body;
  final DateTime? dueDate;

  /// `null` significa que lo atiende quien registra.
  final String? assigneeId;

  /// Automatizaciones elegidas: se ejecutan después de guardar la acción.
  final _MeetingPlan? meeting;
  final _EmailPlan? email;
  final bool keep;
}

/// Equipo de ejecutivos de la sucursal; vacío si no hay permiso para verlo.
Future<List<KildeMember>> _loadTeam(WidgetRef ref) async {
  try {
    return await ref.read(kildeTeamProvider.future);
  } on Object {
    return const [];
  }
}

/// El diálogo guarda con [save] y solo se cierra si resulta, para no perder lo
/// escrito. Devuelve `false` si se cancela.
Future<bool> _askContact(
  BuildContext context,
  List<KildeMember> team, {
  required LeadItem lead,
  required Future<void> Function(_ContactInput input) save,
  bool withRequirement = true,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (context) => _ContactDialog(
      team: team,
      lead: lead,
      withRequirement: withRequirement,
      save: save,
    ),
  );
  return saved ?? false;
}

const _channelIcons = <String, IconData>{
  'CALL': Icons.call_outlined,
  'EMAIL': Icons.mail_outline,
  'MEETING': Icons.videocam_outlined,
  'OTHER': Icons.more_horiz,
};

const _meetingMinutes = [15, 30, 45, 60, 90];

class _ContactDialog extends ConsumerStatefulWidget {
  const _ContactDialog({
    required this.team,
    required this.lead,
    required this.withRequirement,
    required this.save,
  });

  final List<KildeMember> team;
  final LeadItem lead;
  final bool withRequirement;
  final Future<void> Function(_ContactInput input) save;

  @override
  ConsumerState<_ContactDialog> createState() => _ContactDialogState();
}

class _ContactDialogState extends ConsumerState<_ContactDialog> {
  final _text = TextEditingController();
  final _subject = TextEditingController();
  final _message = TextEditingController();
  late var _withRequirement = widget.withRequirement;
  var _channel = 'CALL';
  var _priority = 'NORMAL';
  var _missing = false;
  var _saving = false;
  Object? _error;
  DateTime? _dueDate;
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);
  var _minutes = 30;
  var _calendarId = '';
  String? _assigneeId;

  // Automatizaciones. Correo y reunión arrancan activas al elegir su canal;
  // el guardado deja claro en el botón qué se va a ejecutar.
  var _autoMeeting = true;
  var _autoEmail = true;
  var _keep = false;

  bool get _hasEmail => (widget.lead.email ?? '').trim().isNotEmpty;
  bool get _isMeeting => _channel == 'MEETING';
  bool get _isEmail => _channel == 'EMAIL';

  /// Reunión y correo se ejecutan solo si hay acción de seguimiento.
  bool get _meetingOn => _isMeeting && _withRequirement && _autoMeeting;
  bool get _emailOn => _isEmail && _withRequirement && _autoEmail && _hasEmail;

  @override
  void dispose() {
    _text.dispose();
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  DateTime _meetingStart() {
    final day = _dueDate ?? DateTime.now().add(const Duration(days: 1));
    return DateTime(day.year, day.month, day.day, _time.hour, _time.minute);
  }

  Future<void> _save() async {
    final body = _text.text.trim();
    if (body.isEmpty) {
      setState(() => _missing = true);
      return;
    }
    if (_emailOn &&
        (_subject.text.trim().isEmpty || _message.text.trim().isEmpty)) {
      setState(() => _error = 'Completa el asunto y el mensaje del correo.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.save(
        _ContactInput(
          channel: _channel,
          withRequirement: _withRequirement,
          body: body,
          dueDate: _withRequirement ? _dueDate : null,
          assigneeId: _withRequirement ? _assigneeId : null,
          priority: _priority,
          meeting: _meetingOn
              ? _MeetingPlan(
                  start: _meetingStart(),
                  minutes: _minutes,
                  calendarId: _calendarId,
                )
              : null,
          email: _emailOn
              ? _EmailPlan(
                  subject: _subject.text.trim(),
                  body: _message.text.trim(),
                )
              : null,
          keep: _keep,
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) setState(() => _dueDate = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null && mounted) setState(() => _time = picked);
  }

  void _selectChannel(String code) {
    setState(() => _channel = code);
    if (code == 'EMAIL') _prefillEmail();
  }

  /// Propone asunto y mensaje a partir de la acción; la persona los ajusta.
  void _prefillEmail() {
    final action = _text.text.trim();
    final lead = widget.lead;
    if (_subject.text.isEmpty) {
      final topic = (lead.company ?? '').isNotEmpty ? lead.company! : lead.name;
      _subject.text = 'Seguimiento · $topic';
    }
    if (_message.text.isEmpty) {
      _message.text =
          'Hola ${lead.firstName},\n\n'
          '${action.isEmpty ? '' : '$action\n\n'}'
          'Quedo atento a tus comentarios.\n\nSaludos,';
    }
  }

  String get _saveLabel {
    if (_saving) return 'Guardando...';
    final steps = [
      if (_meetingOn) 'agendar',
      if (_emailOn) 'enviar correo',
    ];
    if (steps.isEmpty) return 'Guardar';
    return 'Guardar y ${steps.join(' y ')}';
  }

  Widget _channelChips(BuildContext context) {
    final custom =
        ref.watch(contactChannelsProvider).value ??
        const <ContactChannelItem>[];
    final options = <(String, String)>[
      for (final entry in contactChannelLabels.entries)
        (entry.key, entry.value),
      for (final item in custom) (item.code, item.name),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (code, name) in options)
          ChoiceChip(
            avatar: Icon(_channelIcons[code] ?? Icons.forum_outlined, size: 16),
            label: Text(name),
            selected: _channel == code,
            onSelected: _saving ? null : (_) => _selectChannel(code),
          ),
        ActionChip(
          avatar: const Icon(Icons.add, size: 16),
          label: const Text('Canal'),
          tooltip: 'Agregar canal',
          onPressed: _saving
              ? null
              : () => addContactChannel(context, ref, _selectChannel),
        ),
      ],
    );
  }

  Widget _meetingBlock(BuildContext context, bool googleReady) {
    final day = _dueDate;
    final calendars = ref.watch(googleCalendarsProvider).value;
    final writable = calendars?.writable ?? const <GoogleCalendarInfo>[];
    final defaultName =
        calendars?.prospectCalendar?.name ?? 'Mi calendario principal';
    return _AutomationCard(
      icon: Icons.videocam_outlined,
      title: 'Agendar en Google Calendar con Meet',
      subtitle: _hasEmail
          ? 'Se invita a ${widget.lead.email}.'
          : 'El prospecto no tiene correo: la reunión queda sin invitado.',
      value: _autoMeeting && googleReady,
      enabled: googleReady && !_saving,
      onChanged: (v) => setState(() => _autoMeeting = v),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          OutlinedButton.icon(
            onPressed: _saving ? null : _pickDate,
            icon: const Icon(Icons.calendar_today, size: 16),
            label: Text(
              day == null ? 'Mañana' : NereusFormat.dateOf(day),
            ),
          ),
          OutlinedButton.icon(
            onPressed: _saving ? null : _pickTime,
            icon: const Icon(Icons.schedule, size: 16),
            label: Text(_time.format(context)),
          ),
          DropdownButton<int>(
            value: _minutes,
            onChanged: _saving
                ? null
                : (value) => setState(() => _minutes = value ?? 30),
            items: [
              for (final m in _meetingMinutes)
                DropdownMenuItem(value: m, child: Text('$m min')),
            ],
          ),
          if (writable.isNotEmpty)
            DropdownButton<String>(
              key: const ValueKey('meeting-calendar'),
              value: writable.any((c) => c.id == _calendarId)
                  ? _calendarId
                  : '',
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _calendarId = value ?? ''),
              items: [
                DropdownMenuItem(
                  value: '',
                  child: Text('Calendario: $defaultName'),
                ),
                for (final c in writable)
                  if (c.id != calendars?.prospectCalendarId)
                    DropdownMenuItem(value: c.id, child: Text(c.name)),
              ],
            ),
        ],
      ),
    );
  }

  Widget _emailBlock(bool googleReady) {
    return _AutomationCard(
      icon: Icons.mail_outline,
      title: 'Enviar correo desde mi Gmail',
      subtitle: _hasEmail
          ? 'Sale a ${widget.lead.email} y queda anotado en el prospecto.'
          : 'El prospecto no tiene correo. Agrégalo para poder enviarlo.',
      value: _autoEmail && googleReady && _hasEmail,
      enabled: googleReady && _hasEmail && !_saving,
      onChanged: (v) => setState(() => _autoEmail = v),
      child: Column(
        children: [
          TextField(
            controller: _subject,
            enabled: !_saving,
            decoration: const InputDecoration(labelText: 'Asunto'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _message,
            enabled: !_saving,
            minLines: 4,
            maxLines: 8,
            decoration: const InputDecoration(
              labelText: 'Mensaje',
              alignLabelWithHint: true,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final due = _dueDate;
    final theme = Theme.of(context);
    final google = ref.watch(googleStatusProvider).value;
    final googleReady = google == null || google.connected;
    final lead = widget.lead;
    // Escritorio: ancho cómodo para la fila de urgencias. Móvil: casi pantalla.
    final screenWidth = MediaQuery.sizeOf(context).width;
    final dialogWidth = screenWidth >= 700
        ? 640.0
        : (screenWidth - 48).clamp(280.0, 640.0);
    final dialog = AlertDialog(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Nueva acción'),
          const SizedBox(height: 2),
          Text(
            [
              lead.name,
              if ((lead.company ?? '').isNotEmpty) lead.company!,
            ].join(' · '),
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
      constraints: BoxConstraints(minWidth: dialogWidth, maxWidth: dialogWidth),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            LeadPrioritySelector(
              value: _priority,
              onChanged: (code) => setState(() => _priority = code),
            ),
            const SizedBox(height: 16),
            Text('¿Cómo fue el contacto?', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            _channelChips(context),
            const SizedBox(height: 16),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.flag_outlined, size: 16),
                  label: Text('Con seguimiento'),
                ),
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.block, size: 16),
                  label: Text('Sin acción'),
                ),
              ],
              selected: {_withRequirement},
              onSelectionChanged: _saving
                  ? null
                  : (value) => setState(() => _withRequirement = value.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              enabled: !_saving,
              decoration: InputDecoration(
                labelText: _withRequirement ? 'Acción' : 'Motivo',
                hintText: _withRequirement
                    ? 'Qué hay que hacer con este prospecto'
                    : 'Por qué no hay acción por ahora',
                errorText: !_missing
                    ? null
                    : _withRequirement
                    ? 'Escribe la acción'
                    : 'Escribe el motivo',
              ),
              maxLines: 3,
              onChanged: (_) {
                if (_missing) setState(() => _missing = false);
              },
            ),
            if (_withRequirement) ...[
              const SizedBox(height: 4),
              if (!_isMeeting)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Fecha de la acción'),
                  subtitle: Text(
                    due == null ? 'Sin fecha' : NereusFormat.dateOf(due),
                  ),
                  trailing: due == null
                      ? const Icon(Icons.calendar_today, size: 18)
                      : IconButton(
                          tooltip: 'Quitar fecha',
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => setState(() => _dueDate = null),
                        ),
                  onTap: _pickDate,
                ),
              DropdownButtonFormField<String?>(
                // Mismo caso que el canal: este SDK aún lee `value`.
                // ignore: deprecated_member_use
                value: _assigneeId,
                decoration: const InputDecoration(labelText: 'Atiende'),
                items: [
                  const DropdownMenuItem<String?>(child: Text('Yo')),
                  for (final member in widget.team)
                    DropdownMenuItem<String?>(
                      value: member.userId,
                      child: Text(member.label),
                    ),
                ],
                onChanged: (value) => setState(() => _assigneeId = value),
              ),
            ],
            ...[
              const SizedBox(height: 18),
              Row(
                children: [
                  Icon(Icons.bolt, size: 18, color: theme.colorScheme.primary),
                  const SizedBox(width: 6),
                  Text(
                    'Se hace solo al guardar',
                    style: theme.textTheme.labelLarge,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (_withRequirement && _isMeeting)
                _meetingBlock(context, googleReady),
              if (_withRequirement && _isEmail) _emailBlock(googleReady),
              if (!googleReady && (_isMeeting || _isEmail))
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'Conecta tu cuenta de Google desde Perfil para agendar o '
                    'enviar correos automáticamente.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              _AutomationCard(
                icon: Icons.sticky_note_2_outlined,
                title: 'Guardar como nota en Google Keep',
                subtitle: 'También queda en las notas del prospecto.',
                value: _keep,
                enabled: !_saving,
                onChanged: (v) => setState(() => _keep = v),
              ),
            ],
          ],
        ),
      ),
      actions: [
        // Junto a los botones para que se vea sin desplazar el formulario.
        if (_error != null)
          Text(
            _error is String
                ? _error! as String
                : userFacingErrorMessage(_error!),
            style: TextStyle(color: theme.colorScheme.error),
          ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saveLabel),
        ),
      ],
    );
    return PopScope(canPop: !_saving, child: dialog);
  }
}

/// Una automatización con interruptor; muestra su detalle cuando está activa.
class _AutomationCard extends StatelessWidget {
  const _AutomationCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.enabled,
    required this.onChanged,
    this.child,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: value
            ? theme.colorScheme.primary.withValues(alpha: 0.06)
            : Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NereusTokens.radiusMd),
          side: BorderSide(
            color: value
                ? theme.colorScheme.primary.withValues(alpha: 0.35)
                : theme.dividerColor,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              dense: true,
              secondary: Icon(icon, size: 20),
              title: Text(title),
              subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
              value: value,
              onChanged: enabled ? onChanged : null,
            ),
            if (value && child != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: child,
              ),
          ],
        ),
      ),
    );
  }
}
