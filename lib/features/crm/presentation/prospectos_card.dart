part of 'prospectos_screen.dart';

/// Tarjeta del tablero. El menú ofrece los mismos movimientos que el arrastre.
class _BoardCard extends StatelessWidget {
  const _BoardCard({
    super.key,
    required this.lead,
    required this.column,
    required this.canWrite,
    required this.draggable,
    required this.actions,
    required this.onEdit,
    required this.onOpen,
  });

  final LeadItem lead;
  final LeadColumn column;
  final bool canWrite;
  final bool draggable;
  final _LeadActions actions;
  final VoidCallback onEdit;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final targets = canWrite
        ? leadMoveTargets(lead, column)
        : const <LeadColumn>[];
    final card = _content(context, targets);
    if (!draggable || targets.isEmpty) return card;
    return Draggable<LeadItem>(
      data: lead,
      affinity: Axis.horizontal,
      feedback: _DragFeedback(
        animate: !MediaQuery.disableAnimationsOf(context),
        child: _content(context, const []),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: card),
      child: card,
    );
  }

  Widget _menu(BuildContext context, List<LeadColumn> targets) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final canConvert = lead.canConvert;
    final clientId = lead.convertedClientId;
    return PopupMenuButton<VoidCallback>(
      tooltip: 'Acciones del prospecto',
      onSelected: (action) => action(),
      itemBuilder: (context) => [
        for (final target in targets)
          PopupMenuItem(
            value: () => actions.move(lead, target),
            child: Text(switch (target) {
              LeadColumn.converted => 'Crear oportunidad',
              LeadColumn.lost => 'Marcar como perdido',
              _ => 'Registrar ${target.label.toLowerCase()}',
            }),
          ),
        if (column == LeadColumn.withRequirement)
          PopupMenuItem(
            value: () => actions.register(lead),
            child: const Text('Requerimiento'),
          ),
        if (column == LeadColumn.withoutRequirement)
          PopupMenuItem(
            value: () => actions.register(lead, withRequirement: false),
            child: const Text('Contacto sin requerimiento'),
          ),
        if (lead.status == 'NEW' && targets.isNotEmpty)
          PopupMenuItem(
            value: () => actions.markContacted(lead),
            child: const Text('Marcar contactado'),
          ),
        if (canConvert)
          PopupMenuItem(
            value: () => actions.convert(lead),
            child: const Text('Convertir en cliente'),
          ),
        PopupMenuItem(value: onEdit, child: const Text('Editar')),
        if (clientId != null)
          PopupMenuItem(
            value: () => context.go('/clients/$clientId'),
            child: const Text('Ver ficha'),
          ),
      ],
      child: Icon(
        Icons.more_horiz,
        size: 18,
        color: dark ? NereusTokens.darkMuted : NereusTokens.inkMuted,
      ),
    );
  }

  Widget _content(BuildContext context, List<LeadColumn> targets) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? NereusTokens.darkInk : NereusTokens.navy;
    final muted = dark ? NereusTokens.darkMuted : NereusTokens.inkMuted;
    final meta = TextStyle(fontSize: 12, height: 1.35, color: ink);
    final withRequirement = lead.requirementOutcome == 'with_requirement';
    final last = withRequirement
        ? lead.requirementText ?? ''
        : lead.noRequirementReason ?? '';
    final attendant =
        lead.requirementAssignedToName ?? lead.assignedToName ?? '';
    final company = lead.company ?? '';
    final created = lead.createdAt;
    final tone = _columnColors[column]!;

    return _LeadCardSurface(
      key: const ValueKey('lead-card'),
      onTap: onOpen,
      stageColor: tone,
      urgencyColor: _urgencyColor(lead),
      semanticLabel: lead.name,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Initials(
                text: leadInitials(company.isEmpty ? lead.name : company),
                color: tone,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lead.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (company.isNotEmpty)
                      Text(
                        company,
                        overflow: TextOverflow.ellipsis,
                        style: meta.copyWith(color: muted),
                      ),
                  ],
                ),
              ),
              if (canWrite) _menu(context, targets),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              LeadPriorityChip(priority: lead.priority),
              if (leadDaysWithoutContact(lead) case final days? when days > 0)
                _MarkPill(
                  icon: Icons.schedule_rounded,
                  label: days == 1
                      ? '1 día sin contacto'
                      : '$days días sin contacto',
                  color: days >= leadStaleDays
                      ? NereusTokens.danger
                      : NereusTokens.slateMuted,
                  emphasized: days >= leadStaleDays,
                ),
            ],
          ),
          if (last.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '${withRequirement ? 'Requerimiento' : 'Motivo'}: $last',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: meta.copyWith(fontSize: 13),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.person_outline_rounded, size: 14, color: muted),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  attendant.isEmpty ? 'Sin responsable' : 'Atiende: $attendant',
                  overflow: TextOverflow.ellipsis,
                  style: meta,
                ),
              ),
            ],
          ),
          _ProspectMarks(lead: lead),
          if (created != null) ...[
            const SizedBox(height: 6),
            Text(
              'Creado ${NereusFormat.dateOf(created.toLocal())}',
              style: meta.copyWith(fontSize: 11.5, color: muted),
            ),
          ],
          if (column == LeadColumn.notContacted && lead.status != 'NEW' ||
              lead.status == 'ARCHIVED' ||
              lead.status == 'CONVERTED') ...[
            const SizedBox(height: 6),
            StatusChip(label: leadStatusLabel(lead.status), tone: tone),
          ],
        ],
      ),
    );
  }
}
