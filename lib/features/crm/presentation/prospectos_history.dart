part of 'prospectos_screen.dart';

/// Requerimiento abierto, destacado en la pestaña Detalle.
class _OpenRequirementCard extends StatelessWidget {
  const _OpenRequirementCard({required this.item, required this.onClose});

  final LeadRequirementItem item;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Requerimiento abierto',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            if (item.text.isNotEmpty) Text(item.text),
            if (onClose != null)
              OutlinedButton.icon(
                onPressed: onClose,
                icon: const Icon(Icons.task_alt, size: 16),
                style: _touchButton,
                label: const Text('Cerrar requerimiento'),
              ),
          ],
        ),
      ),
    );
  }
}

class _TimelineEntry extends StatelessWidget {
  const _TimelineEntry({
    required this.leadId,
    required this.item,
    required this.canWrite,
    required this.onClose,
    required this.onReopen,
    super.key,
  });

  final String leadId;
  final LeadRequirementItem item;
  final bool canWrite;
  final VoidCallback onClose;
  final VoidCallback onReopen;

  @override
  Widget build(BuildContext context) {
    final withRequirement = item.outcome == 'with_requirement';
    final color = withRequirement ? NereusTokens.hydroBlue : NereusTokens.amber;
    final channel = contactChannelLabels[item.channel] ?? item.channelDisplay;
    final body = withRequirement ? item.text : item.reason;
    final meta = [
      if (item.assignedToName.isNotEmpty) 'Atiende: ${item.assignedToName}',
      if (item.dueDate != null) 'Fecha: ${NereusFormat.dateOf(item.dueDate!)}',
      if (item.createdByName.isNotEmpty) 'Registrado por ${item.createdByName}',
    ].join(' · ');
    final closing = [
      'Cerrado: ${closeResultLabels[item.closeResult] ?? item.closeResult}',
      if (item.closedAt != null) NereusFormat.dateTime(item.closedAt),
      if (item.closedByName.isNotEmpty) item.closedByName,
    ].join(' · ');
    final small = Theme.of(context).textTheme.bodySmall;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: color, width: 3)),
        ),
        child: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                [
                  NereusFormat.dateTime(item.created),
                  if (channel.isNotEmpty) channel,
                ].join(' · '),
                style: small,
              ),
              Text(
                item.outcomeDisplay.isNotEmpty
                    ? item.outcomeDisplay
                    : withRequirement
                    ? 'Con requerimiento'
                    : 'Sin requerimiento',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              if (body.isNotEmpty) Text(body),
              if (meta.isNotEmpty) Text(meta, style: small),
              if (item.isClosed) ...[
                Text(closing, style: small),
                if (item.closeReason.isNotEmpty)
                  Text('Motivo: ${item.closeReason}', style: small),
              ],
              if (withRequirement) ...[
                LeadFilesSection(
                  action: TextButton(
                    onPressed: item.isClosed ? onReopen : onClose,
                    child: Text(item.isClosed ? 'Reabrir' : 'Cerrar'),
                  ),
                  parent: (
                    leadId: leadId,
                    requirementId: item.id,
                    noteId: null,
                  ),
                  canWrite: canWrite,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
