part of 'prospectos_screen.dart';

/// Lo que el usuario registra al contactar un prospecto.
class _ContactInput {
  const _ContactInput({
    required this.channel,
    required this.withRequirement,
    required this.body,
    this.dueDate,
    this.assigneeId,
  });

  final String channel;
  final bool withRequirement;

  /// Texto del requerimiento, o motivo si no hay requerimiento.
  final String body;
  final DateTime? dueDate;

  /// `null` significa que lo atiende quien registra.
  final String? assigneeId;
}

String _fmtDate(DateTime day) => DateFormat('dd/MM/yyyy').format(day);

/// Equipo de ejecutivos de la sucursal; vacío si no hay permiso para verlo.
Future<List<KildeMember>> _loadTeam(WidgetRef ref) async {
  try {
    return await ref.read(kildeTeamProvider.future);
  } on Object {
    return const [];
  }
}

Future<_ContactInput?> _askContact(
  BuildContext context,
  List<KildeMember> team,
) async {
  final text = TextEditingController();
  var channel = 'CALL';
  var withRequirement = true;
  DateTime? dueDate;
  String? assigneeId;
  final saved = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setLocal) => AlertDialog(
        title: const Text('Registrar contacto'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                // This Flutter SDK still reads `value` on DropdownButtonFormField.
                // ignore: deprecated_member_use
                value: channel,
                decoration: const InputDecoration(labelText: 'Canal'),
                items: const [
                  DropdownMenuItem(value: 'CALL', child: Text('Llamada')),
                  DropdownMenuItem(value: 'EMAIL', child: Text('Correo')),
                  DropdownMenuItem(value: 'MEETING', child: Text('Reunión')),
                  DropdownMenuItem(value: 'OTHER', child: Text('Otro')),
                ],
                onChanged: (value) =>
                    setLocal(() => channel = value ?? channel),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Hay requerimiento'),
                value: withRequirement,
                onChanged: (value) => setLocal(() => withRequirement = value),
              ),
              TextField(
                controller: text,
                decoration: InputDecoration(
                  labelText: withRequirement ? 'Requerimiento' : 'Motivo',
                ),
                maxLines: 3,
              ),
              if (withRequirement) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Fecha del requerimiento'),
                  subtitle: Text(
                    dueDate == null ? 'Sin fecha' : _fmtDate(dueDate!),
                  ),
                  trailing: dueDate == null
                      ? const Icon(Icons.calendar_today, size: 18)
                      : IconButton(
                          tooltip: 'Quitar fecha',
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => setLocal(() => dueDate = null),
                        ),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: dueDate ?? DateTime.now(),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) setLocal(() => dueDate = picked);
                  },
                ),
                DropdownButtonFormField<String?>(
                  // Mismo caso que el canal: este SDK aún lee `value`.
                  // ignore: deprecated_member_use
                  value: assigneeId,
                  decoration: const InputDecoration(labelText: 'Atiende'),
                  items: [
                    const DropdownMenuItem<String?>(
                      child: Text('Yo'),
                    ),
                    for (final member in team)
                      DropdownMenuItem<String?>(
                        value: member.userId,
                        child: Text(member.label),
                      ),
                  ],
                  onChanged: (value) => setLocal(() => assigneeId = value),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    ),
  );
  final body = text.text.trim();
  text.dispose();
  if (saved != true || body.isEmpty) return null;
  return _ContactInput(
    channel: channel,
    withRequirement: withRequirement,
    body: body,
    dueDate: withRequirement ? dueDate : null,
    assigneeId: withRequirement ? assigneeId : null,
  );
}
