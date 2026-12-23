part of 'prospectos_screen.dart';

/// Acciones sobre un prospecto. Usa el contexto de la pantalla para que la
/// tarjeta pueda reconstruirse o moverse mientras hay un diálogo abierto.
class _LeadActions {
  const _LeadActions(this.context, this.ref, this.onChanged);

  final BuildContext context;
  final WidgetRef ref;
  final Future<void> Function() onChanged;

  CrmRepository get _repo => ref.read(crmRepositoryProvider);

  Future<bool> _run(Future<void> Function() action) async {
    try {
      await action();
      await onChanged();
      return true;
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
      return false;
    }
  }

  Future<void> call(LeadItem lead) => callLead(context, lead);
  Future<void> whatsapp(LeadItem lead) => whatsappLead(context, lead);
  Future<void> email(LeadItem lead) => emailLead(context, ref, lead);
  Future<void> meet(LeadItem lead) => meetLead(context, ref, lead);
  Future<void> saveToGoogle(LeadItem lead) =>
      saveLeadToGoogle(context, ref, lead);

  Future<void> move(LeadItem lead, LeadColumn target) async {
    switch (target) {
      case LeadColumn.notContacted:
        return;
      case LeadColumn.withRequirement || LeadColumn.closedRequirement:
        await register(lead);
      case LeadColumn.withoutRequirement:
        await register(lead, withRequirement: false);
      case LeadColumn.converted:
        await createDeal(lead);
      case LeadColumn.lost:
        await markLost(lead);
    }
  }

  /// `true` si el contacto quedó guardado.
  Future<bool> register(LeadItem lead, {bool withRequirement = true}) async {
    final team = await _loadTeam(ref);
    if (!context.mounted) return false;
    final saved = await _askContact(
      context,
      team,
      lead: lead,
      withRequirement: withRequirement,
      save: (input) async {
        await _repo.registerContact(
          leadId: lead.id,
          channel: input.channel,
          outcome: input.withRequirement
              ? 'with_requirement'
              : 'without_requirement',
          requirementText: input.withRequirement ? input.body : null,
          reason: input.withRequirement ? null : input.body,
          requirementDueDate: input.dueDate,
          requirementAssignedToId: input.assigneeId,
          priority: input.priority,
        );
        // La acción ya quedó guardada: lo automático no la puede deshacer ni
        // duplicar, así que sus fallos se informan aparte.
        await _automate(lead, input);
      },
    );
    if (saved) await onChanged();
    return saved;
  }

  /// Reunión, correo y nota en Keep que la persona pidió al guardar. Cada
  /// paso es independiente y al final se informa qué salió y qué no.
  Future<void> _automate(LeadItem lead, _ContactInput input) async {
    final done = <String>[];
    final failed = <String>[];
    String? openUrl;
    Future<void> step(String name, Future<String?> Function() run) async {
      try {
        final url = await run();
        done.add(name);
        openUrl ??= url;
      } on Object catch (error) {
        failed.add('$name: ${userFacingErrorMessage(error)}');
      }
    }

    final meeting = input.meeting;
    if (meeting != null) {
      await step('Reunión agendada con Meet', () async {
        final result = await _repo.scheduleMeeting(
          leadId: lead.id,
          title: [
            'Reunión',
            lead.name,
            if ((lead.company ?? '').isNotEmpty) lead.company!,
          ].join(' · '),
          start: meeting.start,
          minutes: meeting.minutes,
          attendees: [
            if ((lead.email ?? '').isNotEmpty) lead.email!,
          ],
          description: input.body,
          calendarId: meeting.calendarId,
        );
        return result.meetUrl.isNotEmpty ? result.meetUrl : result.eventUrl;
      });
    }
    final email = input.email;
    if (email != null) {
      await step('Correo enviado', () async {
        await ref
            .read(googleRepositoryProvider)
            .sendLeadEmail(
              leadId: lead.id,
              to: lead.email!,
              subject: email.subject,
              body: email.body,
            );
        return null;
      });
    }
    if (input.keep) {
      try {
        final keep = await ref
            .read(leadRecordsRepositoryProvider)
            .createNoteWithKeep(lead.id, input.body);
        if (keep.created) {
          done.add('Nota en Google Keep');
          openUrl ??= keep.url.isEmpty ? null : keep.url;
        } else {
          done.add('Nota en Nereus');
          failed.add(
            'Keep: ${keep.error.isEmpty ? 'no está disponible.' : keep.error}',
          );
        }
      } on Object catch (error) {
        failed.add('Nota: ${userFacingErrorMessage(error)}');
      }
    }
    if ((done.isEmpty && failed.isEmpty) || !context.mounted) return;
    final link = openUrl;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: Duration(seconds: failed.isEmpty ? 6 : 12),
        content: Text(
          [
            'Acción registrada.',
            if (done.isNotEmpty) '${done.join(' · ')}.',
            if (failed.isNotEmpty) 'No se pudo: ${failed.join(' | ')}',
          ].join(' '),
        ),
        action: link == null
            ? null
            : SnackBarAction(
                label: 'Abrir',
                onPressed: () => launchUrl(
                  Uri.parse(link),
                  mode: LaunchMode.externalApplication,
                ),
              ),
      ),
    );
  }

  /// Cambia la prioridad desde la ficha (PATCH parcial del prospecto).
  Future<bool> setPriority(LeadItem lead, String code) => _run(
    () => _repo.updateLead(
      id: lead.id,
      firstName: lead.firstName,
      priority: code,
    ),
  );

  Future<void> markContacted(LeadItem lead) =>
      _run(() => _repo.setLeadStatus(id: lead.id, status: 'CONTACTED'));

  Future<void> markLost(LeadItem lead) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => const _LostReasonDialog(),
    );
    if (reason == null || !context.mounted) return;
    await _run(
      () => _repo.setLeadStatus(
        id: lead.id,
        status: 'LOST',
        noRequirementReason: reason,
      ),
    );
  }

  /// El API convierte creando otra empresa, sin mirar la ya vinculada.
  Future<void> convert(LeadItem lead) async {
    await _run(() async {
      final links = (await _repo.lead(lead.id)).links;
      if (links.clientId == null) {
        await _repo.convertLead(lead.id);
      } else if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Ya está vinculado a ${links.clientName ?? 'una empresa'}. '
              'Pasa a cliente al aceptar la cotización.',
            ),
          ),
        );
      }
    });
  }

  /// Con el formulario completo, pero la oportunidad solo puede nacer en la
  /// primera etapa (Prospección): después avanza en el Pipeline.
  Future<void> createDeal(LeadItem lead) async {
    await _run(() async {
      final links = (await _repo.lead(lead.id)).links;
      final stages = await ref.read(opportunityStagesProvider.future);
      final clients = await ref.read(customerClientsProvider.future);
      if (!context.mounted) return;
      final open = [
        for (final stage in stages)
          if (!stage.isClosed) stage,
      ]..sort((a, b) => a.order.compareTo(b.order));
      if (open.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('El pipeline todavía no tiene etapas.')),
        );
        return;
      }
      final company = links.clientName ?? lead.company ?? '';
      final created = await showEntitySheet<bool>(
        context: context,
        title: 'Nueva oportunidad',
        child: OpportunityForm(
          stages: [open.first],
          lockStage: true,
          clients: clients,
          initialClientId: links.clientId ?? lead.convertedClientId,
          initialClientName: company,
          initialLeadId: lead.id,
          initialRegion: lead.regionEffective ?? lead.region,
          initialCommune: lead.commune,
          initialTitle: company.isNotEmpty ? company : lead.firstName,
        ),
      );
      if (created != true || !context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Oportunidad creada en ${open.first.name}.')),
      );
    });
  }
}

class _LostReasonDialog extends StatefulWidget {
  const _LostReasonDialog();

  @override
  State<_LostReasonDialog> createState() => _LostReasonDialogState();
}

class _LostReasonDialogState extends State<_LostReasonDialog> {
  final _text = TextEditingController();
  var _missing = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Marcar como perdido'),
      content: TextField(
        controller: _text,
        decoration: InputDecoration(
          labelText: 'Motivo',
          errorText: _missing ? 'Escribe el motivo' : null,
        ),
        maxLines: 3,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            final reason = _text.text.trim();
            if (reason.isEmpty) {
              setState(() => _missing = true);
            } else {
              Navigator.pop(context, reason);
            }
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
