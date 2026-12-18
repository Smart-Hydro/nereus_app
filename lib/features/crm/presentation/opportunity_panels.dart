part of 'opportunity_screen.dart';

class _StagePicker extends StatelessWidget {
  const _StagePicker({
    required this.stages,
    required this.currentId,
    required this.notes,
    required this.enabled,
    required this.onMove,
  });

  final List<OpportunityStageItem> stages;
  final String? currentId;
  final String? notes;
  final bool enabled;
  final ValueChanged<String> onMove;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final stage in stages)
        if (stage.isVisible || stage.id == currentId) stage,
    ];
    final currentIndex = shown.indexWhere((s) => s.id == currentId);
    final tone = NereusTokens.readable(context, NereusTokens.hydroBlue);
    final muted = NereusTokens.text(context).withValues(alpha: 0.7);
    final current = currentIndex < 0 ? null : shown[currentIndex];
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Etapa del pipeline',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const Spacer(),
              if (current != null)
                Text(
                  '${current.probability.round()}% de probabilidad',
                  style: TextStyle(
                    color: tone,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, box) {
              final steps = [
                for (var i = 0; i < shown.length; i++)
                  _StageStep(
                    stage: shown[i],
                    index: i + 1,
                    passed: currentIndex >= 0 && i < currentIndex,
                    current: i == currentIndex,
                    tone: tone,
                    muted: muted,
                    onTap: enabled && i != currentIndex
                        ? () => onMove(shown[i].id)
                        : null,
                  ),
              ];
              // En celular las etapas van en una sola fila que se desliza.
              if (box.maxWidth < 560) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    spacing: 8,
                    children: steps,
                  ),
                );
              }
              return Wrap(spacing: 8, runSpacing: 8, children: steps);
            },
          ),
          if (notes != null && notes!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(notes!, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ],
      ),
    );
  }
}

class _StageStep extends StatelessWidget {
  const _StageStep({
    required this.stage,
    required this.index,
    required this.passed,
    required this.current,
    required this.tone,
    required this.muted,
    required this.onTap,
  });

  final OpportunityStageItem stage;
  final int index;
  final bool passed;
  final bool current;
  final Color tone;
  final Color muted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final lost = !stage.isWon && stage.isClosed;
    final color = lost
        ? NereusTokens.readable(context, NereusTokens.danger)
        : tone;
    return Semantics(
      button: onTap != null,
      selected: current,
      label: '${stage.name}${current ? ', etapa actual' : ''}',
      child: Material(
        color: current ? color.withValues(alpha: 0.16) : Colors.transparent,
        shape: StadiumBorder(
          side: BorderSide(
            color: current
                ? color
                : passed
                ? color.withValues(alpha: 0.45)
                : NereusTokens.hairline(context),
            width: current ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (passed)
                  Icon(Icons.check_circle_rounded, size: 16, color: color)
                else
                  Container(
                    width: 18,
                    height: 18,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: current ? color : null,
                      border: current ? null : Border.all(color: muted),
                    ),
                    child: Text(
                      '$index',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: current ? Colors.white : muted,
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                Text(
                  stage.name,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: current ? FontWeight.w800 : FontWeight.w500,
                    color: current
                        ? NereusTokens.text(context)
                        : passed
                        ? NereusTokens.text(context)
                        : muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Proposal panel styled after `Propuestas económicas` in `nereus_smarthydro/src/routes/crm.tsx`.
class _Proposals extends StatelessWidget {
  const _Proposals({
    required this.items,
    required this.loading,
    required this.onAdd,
    required this.onDelete,
  });

  final List<ProposalItem> items;
  final bool loading;
  final VoidCallback? onAdd;
  final ValueChanged<String>? onDelete;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final line = dark ? NereusTokens.darkLine : NereusTokens.line;
    final muted = dark ? NereusTokens.darkMuted : NereusTokens.inkMuted;
    final grandTotal = items.fold<double>(
      0,
      (acc, item) =>
          acc +
          (item.totalPrice == 0
              ? item.quantity * item.unitPrice * (1 - item.discount / 100)
              : item.totalPrice),
    );
    return GlassCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: line)),
            ),
            child: _SectionTitle(
              title: 'Detalle de ítems',
              action: '+ Agregar ítem',
              onPressed: onAdd,
            ),
          ),
          if (loading) const LinearProgressIndicator(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!loading && items.isEmpty)
                  Text(
                    'Opcional: detalla ítems y cantidades. La cotización formal se crea en el bloque Cotización.',
                    style: TextStyle(fontSize: 13, color: muted),
                  ),
                for (final item in items)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: line)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.label,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                [
                                  '${item.quantity.toStringAsFixed(item.quantity == item.quantity.roundToDouble() ? 0 : 1)} × ${clp(item.unitPrice)}',
                                  if (item.discount > 0)
                                    '-${item.discount.round()}%',
                                ].join(' · '),
                                style: TextStyle(fontSize: 12, color: muted),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          clp(
                            item.totalPrice == 0
                                ? item.quantity *
                                      item.unitPrice *
                                      (1 - item.discount / 100)
                                : item.totalPrice,
                          ),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (onDelete != null) ...[
                          const SizedBox(width: 6),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(Icons.close, size: 16, color: muted),
                            tooltip: 'Quitar ítem',
                            onPressed: () => onDelete!(item.id),
                          ),
                        ],
                      ],
                    ),
                  ),
                if (items.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total propuesta',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        clp(grandTotal),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: NereusTokens.text(context),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.action,
    required this.onPressed,
  });

  final String title;
  final String action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        if (onPressed != null)
          OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 30),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: Text(action, style: const TextStyle(fontSize: 12)),
          ),
      ],
    );
  }
}

/// Qué falta para derivar a Strøm, con lo ya cumplido marcado.
class _DeriveChecklist extends StatelessWidget {
  const _DeriveChecklist({
    required this.hasSurvey,
    required this.hasAccepted,
    required this.hasPo,
  });

  final bool hasSurvey;
  final bool hasAccepted;
  final bool hasPo;

  @override
  Widget build(BuildContext context) {
    final ok = NereusTokens.readable(context, NereusTokens.emerald);
    final muted = NereusTokens.text(context).withValues(alpha: 0.7);
    Widget item(String label, bool done) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          done ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
          size: 16,
          color: done ? ok : muted,
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: done ? FontWeight.w700 : FontWeight.w500,
            color: done ? ok : muted,
          ),
        ),
      ],
    );
    return GlassCard(
      child: Wrap(
        spacing: 20,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Para derivar a Strøm',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          item('Ficha de levantamiento', hasSurvey),
          item('Cotización aceptada', hasAccepted),
          item('Orden de compra', hasPo),
        ],
      ),
    );
  }
}
