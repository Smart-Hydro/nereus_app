part of 'prospectos_screen.dart';

class _EmptyProspectos extends StatelessWidget {
  const _EmptyProspectos({required this.onCreate});

  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: GlassCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sin prospectos',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Un prospecto es un contacto que todavía no es cliente. Después se califica y se pasa a la ficha.',
              ),
              if (onCreate != null) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: onCreate,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Nuevo prospecto'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Lead row card styled after `nereus_smarthydro/src/routes/crm.tsx`.
class _LeadCard extends ConsumerWidget {
  const _LeadCard({
    required this.lead,
    required this.canWrite,
    required this.onChanged,
    required this.onEdit,
  });

  final LeadItem lead;
  final bool canWrite;
  final Future<void> Function() onChanged;
  final VoidCallback onEdit;

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
      await onChanged();
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _markLost(BuildContext context, CrmRepository repo) async {
    final text = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Marcar como perdido'),
        content: TextField(
          controller: text,
          decoration: const InputDecoration(labelText: 'Motivo'),
          maxLines: 3,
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
    );
    final reason = text.text.trim();
    text.dispose();
    if (saved != true || reason.isEmpty) return;
    if (!context.mounted) return;
    await _run(
      context,
      () => repo.setLeadStatus(
        id: lead.id,
        status: 'LOST',
        noRequirementReason: reason,
      ),
    );
  }

  Future<void> _register(BuildContext context, CrmRepository repo) async {
    final text = TextEditingController();
    var channel = 'CALL';
    var withRequirement = true;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Registrar contacto'),
          content: Column(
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
            ],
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
    if (saved != true || body.isEmpty) return;
    if (!context.mounted) return;
    await _run(
      context,
      () => repo.registerContact(
        leadId: lead.id,
        channel: channel,
        outcome: withRequirement ? 'with_requirement' : 'without_requirement',
        requirementText: withRequirement ? body : null,
        reason: withRequirement ? null : body,
      ),
    );
  }

  /// El API convierte creando otra empresa, sin mirar la ya vinculada.
  Future<void> _convert(BuildContext context, CrmRepository repo) async {
    await _run(context, () async {
      final links = (await repo.lead(lead.id)).links;
      if (links.clientId == null) {
        await repo.convertLead(lead.id);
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

  Future<void> _createDeal(BuildContext context, WidgetRef ref) async {
    await _run(context, () async {
      final links = (await ref.read(crmRepositoryProvider).lead(lead.id)).links;
      final stages = await ref.read(opportunityStagesProvider.future);
      final clients = await ref.read(customerClientsProvider.future);
      if (!context.mounted) return;
      if (stages.isEmpty) {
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
          stages: stages,
          clients: clients,
          initialClientId: links.clientId ?? lead.convertedClientId,
          initialClientName: company,
          initialLeadId: lead.id,
          initialTitle: company.isNotEmpty ? company : lead.firstName,
        ),
      );
      if (created != true) return;
      ref
        ..invalidate(opportunitiesProvider())
        ..invalidate(crmSummaryProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Oportunidad creada en el Pipeline.')),
      );
    });
  }

  Future<void> _qualify(BuildContext context, CrmRepository repo) async {
    if (lead.requirementOutcome != 'with_requirement') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Registra el requerimiento del prospecto antes de calificarlo.',
          ),
        ),
      );
      return;
    }
    await _run(context, () async {
      await repo.setLeadStatus(id: lead.id, status: 'QUALIFIED');
      if (context.mounted) showFriendlyOk(context, 'Prospecto calificado.');
    });
  }

  Color _statusColor(String status) {
    return switch (status) {
      'NEW' => NereusTokens.hydroBlue,
      'CONTACTED' => NereusTokens.amber,
      'QUALIFIED' => NereusTokens.navy,
      'CONVERTED' => NereusTokens.emerald,
      'LOST' => NereusTokens.danger,
      _ => NereusTokens.slateMuted,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(crmRepositoryProvider);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? NereusTokens.darkInk : NereusTokens.navy;
    final detail = [
      if (lead.company != null && lead.company!.isNotEmpty) lead.company!,
      if (lead.phone != null && lead.phone!.isNotEmpty) lead.phone!,
      if (lead.email != null && lead.email!.isNotEmpty) lead.email!,
    ].join(' · ');
    final accent = _statusColor(lead.status);

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  lead.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (lead.originLabel != null)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    lead.originLabel!,
                    style: TextStyle(fontSize: 13, color: ink),
                  ),
                ),
              StatusChip(
                label: leadStatusLabel(lead.status),
                tone: accent,
              ),
            ],
          ),
          if (detail.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              detail,
              style: TextStyle(fontSize: 13, height: 1.35, color: ink),
            ),
          ],
          if (lead.requirementOutcome == 'with_requirement' &&
              (lead.requirementText ?? '').isNotEmpty)
            Text(
              'Requerimiento: ${lead.requirementText}',
              style: TextStyle(
                fontSize: 13,
                height: 1.35,
                color: ink,
              ),
            ),
          if (lead.requirementOutcome == 'without_requirement')
            Text(
              'Sin requerimiento: ${lead.noRequirementReason ?? lead.requirementText ?? ''}',
              style: TextStyle(
                fontSize: 13,
                height: 1.35,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
          if (lead.notes != null && lead.notes!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              lead.notes!,
              style: TextStyle(
                fontSize: 13,
                height: 1.35,
                color: ink,
              ),
            ),
          ],
          if (canWrite) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (lead.status != 'CONVERTED' && lead.status != 'LOST')
                  OutlinedButton(
                    onPressed: () => _register(context, repo),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 30),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: const Text(
                      'Requerimiento',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                if (lead.status == 'NEW')
                  OutlinedButton(
                    onPressed: () => _run(
                      context,
                      () =>
                          repo.setLeadStatus(id: lead.id, status: 'CONTACTED'),
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 30),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: const Text(
                      'Contactado',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                if ((lead.status == 'NEW' || lead.status == 'CONTACTED') &&
                    lead.requirementOutcome != 'without_requirement')
                  OutlinedButton(
                    onPressed: () => _qualify(context, repo),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 30),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: const Text(
                      'Calificar',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                if (lead.status != 'LOST')
                  TextButton(
                    onPressed: () => _createDeal(context, ref),
                    child: const Text('Crear oportunidad'),
                  ),
                TextButton(
                  onPressed: onEdit,
                  child: const Text('Editar'),
                ),
                if (lead.status != 'LOST' && lead.status != 'CONVERTED')
                  TextButton(
                    onPressed: () => _markLost(context, repo),
                    child: const Text('Perdido'),
                  ),
                if (lead.canConvert)
                  TextButton(
                    onPressed: () => _convert(context, repo),
                    child: const Text('Convertir en cliente'),
                  ),
                if (lead.convertedClientId != null)
                  TextButton(
                    onPressed: () =>
                        context.go('/clients/${lead.convertedClientId}'),
                    child: const Text('Ver ficha →'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
