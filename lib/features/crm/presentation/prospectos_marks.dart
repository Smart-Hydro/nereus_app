part of 'prospectos_screen.dart';

/// Última gestión del prospecto, como una entrada de bitácora.
class _LogEntry extends StatelessWidget {
  const _LogEntry({required this.lead, required this.color});

  final LeadItem lead;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    final withRequirement = lead.requirementOutcome == 'with_requirement';
    final text =
        (withRequirement ? lead.requirementText : lead.noRequirementReason) ??
        '';
    final last = lead.lastContactAt;
    final record = leadLastRequirementLabel(lead);
    final head = [
      if (last != null) NereusFormat.dateOf(last.toLocal()),
      ?record,
    ];
    final created = lead.createdAt;
    final empty = head.isEmpty && text.isEmpty;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(left: 10),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(
            color: NereusTokens.readable(context, color).withValues(alpha: 0.5),
            width: 2,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in head)
            Text(
              line,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: muted,
              ),
            ),
          if (text.isNotEmpty)
            Text(
              '${withRequirement ? 'Requerimiento' : 'Motivo'}: $text',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, height: 1.35),
            ),
          if (empty)
            Text(
              created == null
                  ? 'Sin gestiones todavía'
                  : 'Sin gestiones desde el '
                        '${NereusFormat.dateOf(created.toLocal())}',
              style: TextStyle(fontSize: 12, color: muted),
            ),
        ],
      ),
    );
  }
}
