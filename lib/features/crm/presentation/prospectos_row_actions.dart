part of 'prospectos_screen.dart';

/// Acciones de una fila: registrar, convertir u oportunidad, como en el tablero.
class _RowMenu extends StatelessWidget {
  const _RowMenu({required this.lead, required this.actions});

  final LeadItem lead;
  final _LeadActions actions;

  @override
  Widget build(BuildContext context) {
    final open = !lead.isClosed;
    return PopupMenuButton<VoidCallback>(
      tooltip: 'Acciones del prospecto',
      icon: const Icon(Icons.more_horiz, size: 18),
      onSelected: (action) => action(),
      itemBuilder: (context) => [
        if (open)
          PopupMenuItem(
            value: () => actions.register(lead),
            child: const Text('Registrar acción'),
          ),
        if (open)
          PopupMenuItem(
            value: () => actions.register(lead, withRequirement: false),
            child: const Text('Contacto sin acción'),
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
        if (lead.canConvert)
          PopupMenuItem(
            value: () => actions.convert(lead),
            child: const Text('Convertir en cliente'),
          ),
        if (open && !lead.hasOpportunity)
          PopupMenuItem(
            value: () => actions.createDeal(lead),
            child: const Text('Crear oportunidad'),
          ),
      ],
    );
  }
}

/// Fila compacta para móvil: nombre, prioridad y etapa; tocar abre la ficha.
class _CompactLeadRow extends StatelessWidget {
  const _CompactLeadRow({required this.lead, required this.onOpen});

  final LeadItem lead;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? NereusTokens.darkMuted : NereusTokens.inkMuted;
    final line = dark ? NereusTokens.darkLine : NereusTokens.line;
    return InkWell(
      onTap: onOpen,
      child: Container(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: line, width: 0.8)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lead.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    leadColumnOf(lead).label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                  if (leadDatesLine(lead) case final dates?)
                    Text(
                      dates,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: leadRequirementOverdue(lead)
                            ? NereusTokens.danger
                            : muted,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            LeadPriorityChip(priority: lead.priority),
            Icon(Icons.chevron_right_rounded, color: muted),
          ],
        ),
      ),
    );
  }
}
