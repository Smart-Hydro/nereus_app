part of 'prospectos_screen.dart';

/// Requerimiento abierto, destacado en la pestaña Detalle.
/// La acción que sigue abierta: qué es, para cuándo y cómo se cierra. El
/// resultado se elige aquí mismo; el diálogo solo pide el motivo.
class _OpenRequirementCard extends StatelessWidget {
  const _OpenRequirementCard({required this.item, required this.onClose});

  final LeadRequirementItem item;
  final ValueChanged<String>? onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final due = item.dueDate;
    final overdue =
        due != null &&
        DateTime(due.year, due.month, due.day).isBefore(
          DateTime.now().copyWith(
            hour: 0,
            minute: 0,
            second: 0,
            millisecond: 0,
            microsecond: 0,
          ),
        );
    final tone = overdue ? NereusTokens.danger : NereusTokens.hydroBlue;
    final channel = contactChannelLabels[item.channel] ?? item.channelDisplay;
    final meta = [
      if (channel.isNotEmpty) channel,
      if (item.assignedToName.isNotEmpty) 'Atiende: ${item.assignedToName}',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(shape: BoxShape.circle, color: tone),
              ),
              const SizedBox(width: 8),
              Text(
                'Acción abierta',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              if (due != null)
                Text(
                  overdue
                      ? 'Venció el ${NereusFormat.dateOf(due)}'
                      : 'Para el ${NereusFormat.dateOf(due)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: overdue
                        ? NereusTokens.readable(context, NereusTokens.danger)
                        : muted,
                    fontWeight: overdue ? FontWeight.w700 : null,
                  ),
                ),
            ],
          ),
          if (item.text.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(item.text, style: theme.textTheme.bodyLarge),
          ],
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              meta,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ],
          if (onClose != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => onClose!('procede'),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    style: _touchButton,
                    label: const Text('Procede'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => onClose!('no_procede'),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    style: _touchButton.merge(
                      OutlinedButton.styleFrom(
                        side: BorderSide.none,
                        backgroundColor: NereusTokens.danger.withValues(
                          alpha: 0.10,
                        ),
                        foregroundColor: NereusTokens.readable(
                          context,
                          NereusTokens.danger,
                        ),
                      ),
                    ),
                    label: const Text('No procede'),
                  ),
                ),
              ],
            ),
          ],
        ],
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
                    ? 'Con acción'
                    : 'Sin acción',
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
