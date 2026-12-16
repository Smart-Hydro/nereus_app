part of 'prospectos_screen.dart';

/// Lo que el usuario registra al contactar un prospecto.
class _ContactInput {
  const _ContactInput({
    required this.channel,
    required this.withRequirement,
    required this.body,
    this.dueDate,
    this.assigneeId,
    this.priority = 'NORMAL',
  });

  final String priority;

  final String channel;
  final bool withRequirement;

  /// Texto del requerimiento, o motivo si no hay requerimiento.
  final String body;
  final DateTime? dueDate;

  /// `null` significa que lo atiende quien registra.
  final String? assigneeId;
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
  required Future<void> Function(_ContactInput input) save,
  bool withRequirement = true,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (context) => _ContactDialog(
      team: team,
      withRequirement: withRequirement,
      save: save,
    ),
  );
  return saved ?? false;
}

class _ContactDialog extends StatefulWidget {
  const _ContactDialog({
    required this.team,
    required this.withRequirement,
    required this.save,
  });

  final List<KildeMember> team;
  final bool withRequirement;
  final Future<void> Function(_ContactInput input) save;

  @override
  State<_ContactDialog> createState() => _ContactDialogState();
}

class _ContactDialogState extends State<_ContactDialog> {
  final _text = TextEditingController();
  late var _withRequirement = widget.withRequirement;
  var _channel = 'CALL';
  var _priority = 'NORMAL';
  var _missing = false;
  var _saving = false;
  Object? _error;
  DateTime? _dueDate;
  String? _assigneeId;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final body = _text.text.trim();
    if (body.isEmpty) {
      setState(() => _missing = true);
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

  @override
  Widget build(BuildContext context) {
    final due = _dueDate;
    // Escritorio: ancho cómodo para la fila de urgencias. Móvil: casi pantalla.
    final screenWidth = MediaQuery.sizeOf(context).width;
    final dialogWidth = screenWidth >= 700
        ? 640.0
        : (screenWidth - 48).clamp(280.0, 640.0);
    final dialog = AlertDialog(
      title: const Text('Nuevo requerimiento'),
      constraints: BoxConstraints(minWidth: dialogWidth, maxWidth: dialogWidth),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LeadPrioritySelector(
              value: _priority,
              onChanged: (code) => setState(() => _priority = code),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              // This Flutter SDK still reads `value` on DropdownButtonFormField.
              // ignore: deprecated_member_use
              value: _channel,
              decoration: const InputDecoration(
                labelText: 'Canal del contacto',
              ),
              items: [
                for (final entry in contactChannelLabels.entries)
                  DropdownMenuItem(value: entry.key, child: Text(entry.value)),
              ],
              onChanged: (value) =>
                  setState(() => _channel = value ?? _channel),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Hay requerimiento'),
              value: _withRequirement,
              onChanged: (value) => setState(() => _withRequirement = value),
            ),
            TextField(
              controller: _text,
              decoration: InputDecoration(
                labelText: _withRequirement ? 'Requerimiento' : 'Motivo',
                errorText: !_missing
                    ? null
                    : _withRequirement
                    ? 'Escribe el requerimiento'
                    : 'Escribe el motivo',
              ),
              maxLines: 3,
            ),
            if (_withRequirement) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Fecha del requerimiento'),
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
          ],
        ),
      ),
      actions: [
        // Junto a los botones para que se vea sin desplazar el formulario.
        if (_error != null)
          Text(
            userFacingErrorMessage(_error!),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Guardando...' : 'Guardar'),
        ),
      ],
    );
    return PopScope(canPop: !_saving, child: dialog);
  }
}
