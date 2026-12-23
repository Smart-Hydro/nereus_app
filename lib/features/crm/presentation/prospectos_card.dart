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
              LeadColumn.withRequirement => 'Registrar con acción',
              LeadColumn.withoutRequirement => 'Registrar sin acción',
              _ => 'Registrar ${target.label.toLowerCase()}',
            }),
          ),
        if (column == LeadColumn.withRequirement ||
            column == LeadColumn.closedRequirement)
          PopupMenuItem(
            value: () => actions.register(lead),
            child: const Text('Acción'),
          ),
        if (column == LeadColumn.withoutRequirement)
          PopupMenuItem(
            value: () => actions.register(lead, withRequirement: false),
            child: const Text('Contacto sin acción'),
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
        if ((lead.phone ?? '').trim().isNotEmpty) ...[
          PopupMenuItem(
            value: () => actions.call(lead),
            child: const Text('Llamar'),
          ),
          PopupMenuItem(
            value: () => actions.whatsapp(lead),
            child: const Text('WhatsApp'),
          ),
        ],
        if ((lead.email ?? '').trim().isNotEmpty)
          PopupMenuItem(
            value: () => actions.email(lead),
            child: const Text('Escribir un correo'),
          ),
        PopupMenuItem(
          value: () => actions.meet(lead),
          child: const Text('Agendar reunión con Meet'),
        ),
        if (canSaveToGoogle(lead))
          PopupMenuItem(
            value: () => actions.saveToGoogle(lead),
            child: const Text('Guardar en Google Contactos'),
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
    final muted = inkOf(context);
    final attendant =
        lead.requirementAssignedToName ?? lead.assignedToName ?? '';
    final company = lead.company ?? '';
    final who = [
      if ((lead.jobTitleName ?? '').isNotEmpty) lead.jobTitleName!,
      if (company.isNotEmpty) company,
    ].join(' · ');
    final phone = lead.phone ?? '';
    final origin = lead.originLabel ?? '';
    final due = column == LeadColumn.withRequirement
        ? lead.requirementDueDate
        : null;
    final overdue = leadRequirementOverdue(lead);
    final danger = NereusTokens.readable(context, NereusTokens.danger);
    final small = TextStyle(fontSize: 12, height: 1.4, color: muted);
    final tone = _columnColors[column]!;
    final days = leadDaysWithoutContact(lead) ?? 0;

    return _LeadCardSurface(
      key: const ValueKey('lead-card'),
      onTap: onOpen,
      stageColor: tone,
      semanticLabel: lead.name,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                    if (who.isNotEmpty)
                      Text(
                        who,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: small,
                      ),
                  ],
                ),
              ),
              if (canWrite) _menu(context, targets),
            ],
          ),
          if (LeadPriority.normalize(lead.priority) != 'NORMAL') ...[
            const SizedBox(height: 8),
            LeadPriorityChip(priority: lead.priority),
          ],
          const SizedBox(height: 10),
          _LogEntry(lead: lead, color: tone),
          const SizedBox(height: 10),
          if (phone.isNotEmpty)
            _IconLine(icon: KildeIcons.phone, text: phone, style: small),
          _IconLine(
            icon: KildeIcons.owner,
            text: attendant.isEmpty ? 'Sin responsable' : attendant,
            style: small,
          ),
          if (due != null)
            _IconLine(
              icon: overdue ? KildeIcons.overdue : KildeIcons.due,
              text:
                  '${overdue ? 'Vencida' : 'Vence'}: ${NereusFormat.dateOf(due)}',
              style: small.copyWith(
                color: overdue ? danger : null,
                fontWeight: overdue ? FontWeight.w700 : null,
              ),
            ),
          if (days > 0)
            _IconLine(
              icon: days >= leadStaleDays
                  ? KildeIcons.noContact
                  : KildeIcons.contacted,
              text: days == 1
                  ? '1 día sin contacto'
                  : '$days días sin contacto',
              style: small.copyWith(
                color: days >= leadStaleDays ? danger : null,
              ),
            ),
          if (origin.isNotEmpty)
            _IconLine(icon: KildeIcons.origin, text: origin, style: small),
          if (column == LeadColumn.notContacted && lead.status != 'NEW' ||
              lead.status == 'ARCHIVED' ||
              lead.status == 'CONVERTED') ...[
            const SizedBox(height: 6),
            StatusChip(
              label: leadStatusLabel(lead.status),
              tone: tone,
              icon: lead.status == 'CONVERTED'
                  ? KildeIcons.converted
                  : (lead.status == 'NEW' ? null : KildeIcons.lost),
            ),
          ],
        ],
      ),
    );
  }
}

/// Línea de texto con icono opcional delante (alerta: icono + color + texto).
class _IconLine extends StatelessWidget {
  const _IconLine({required this.text, required this.style, this.icon});

  final String text;
  final TextStyle style;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    if (icon == null) return Text(text, style: style);
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: style.color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(text, style: style, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}
