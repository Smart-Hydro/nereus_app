part of 'prospectos_screen.dart';

/// Marcas de una tarjeta: vencimiento, último requerimiento y origen.
/// Se muestran solo cuando hay algo que decir.
class _ProspectMarks extends StatelessWidget {
  const _ProspectMarks({required this.lead});

  final LeadItem lead;

  @override
  Widget build(BuildContext context) {
    final overdue = leadRequirementOverdue(lead);
    final due = lead.requirementOutcome == 'with_requirement'
        ? lead.requirementDueDate
        : null;
    final lastRecord = leadLastRequirementLabel(lead);
    final origin = lead.originLabel ?? '';
    if (due == null && lastRecord == null && origin.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          if (due != null)
            _MarkPill(
              icon: overdue
                  ? Icons.warning_amber_rounded
                  : Icons.event_outlined,
              label:
                  '${overdue ? 'Vencida' : 'Vence'}: '
                  '${NereusFormat.dateOf(due)}',
              color: overdue ? NereusTokens.danger : NereusTokens.slateMuted,
              emphasized: overdue,
            ),
          if (lastRecord != null)
            _MarkPill(
              icon: _channelIcon(lead.lastContactChannel),
              label: lastRecord,
              color: NereusTokens.hydroBlue,
            ),
          if (origin.isNotEmpty)
            _MarkPill(
              icon: Icons.sell_outlined,
              label: origin,
              color: NereusTokens.slateMuted,
            ),
        ],
      ),
    );
  }

  static IconData _channelIcon(String? channel) {
    return switch (channel) {
      'CALL' => Icons.call_outlined,
      'EMAIL' => Icons.mail_outline_rounded,
      'MEETING' => Icons.groups_outlined,
      _ => Icons.chat_bubble_outline_rounded,
    };
  }
}

class _MarkPill extends StatelessWidget {
  const _MarkPill({
    required this.icon,
    required this.label,
    required this.color,
    this.emphasized = false,
  });

  /// Con borde, para lo que pide atención.
  final bool emphasized;

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = NereusTokens.readable(context, color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: ink.withValues(alpha: dark ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(NereusTokens.radiusPill),
        border: emphasized
            ? Border.all(color: ink.withValues(alpha: 0.45))
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: ink),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
