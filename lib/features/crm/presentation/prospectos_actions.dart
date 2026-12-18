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
      withRequirement: withRequirement,
      save: (input) => _repo.registerContact(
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
      ),
    );
    if (saved) await onChanged();
    return saved;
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
