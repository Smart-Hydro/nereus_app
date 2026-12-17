part of 'pipeline_screen.dart';

class _PipelineBody extends StatelessWidget {
  const _PipelineBody({
    required this.wide,
    required this.loading,
    required this.failed,
    required this.seeding,
    required this.stageError,
    required this.dealError,
    required this.stageList,
    required this.items,
    required this.canWrite,
    required this.canSeed,
    required this.onRetry,
    required this.onSeed,
    required this.onOpen,
    required this.onMove,
  });

  final bool wide;
  final bool loading;
  final bool failed;
  final bool seeding;
  final Object? stageError;
  final Object? dealError;
  final List<OpportunityStageItem> stageList;
  final List<OpportunityItem> items;
  final bool canWrite;
  final bool canSeed;
  final VoidCallback onRetry;
  final VoidCallback onSeed;
  final ValueChanged<String> onOpen;
  final void Function(String id, String stageId)? onMove;

  @override
  Widget build(BuildContext context) {
    if (stageList.isEmpty && (loading || failed)) {
      return AsyncBody(
        isLoading: loading,
        hasError: failed,
        isEmpty: true,
        errorMessage: userFacingErrorMessage(
          stageError ?? dealError ?? 'Error',
        ),
        isNetworkError: isNetworkFailure(stageError ?? dealError ?? 'Error'),
        onRetry: onRetry,
        child: const SizedBox.shrink(),
      );
    }
    if (stageList.isEmpty) {
      return _EmptyStages(
        canWrite: canWrite,
        canSeed: canSeed,
        seeding: seeding,
        onSeed: onSeed,
      );
    }

    final stageIds = {for (final s in stageList) s.id};
    final orphans = [
      for (final item in items)
        if (item.stageId == null || !stageIds.contains(item.stageId)) item,
    ];
    final effectiveStages = [
      ...stageList,
      if (orphans.isNotEmpty)
        const OpportunityStageItem(
          id: '__orphan__',
          name: 'Sin etapa asignada',
          order: 999,
          probability: 0,
          color: '#64748B',
        ),
    ];

    List<OpportunityItem> inStage(OpportunityStageItem stage) =>
        stage.id == '__orphan__'
        ? orphans
        : [
            for (final item in items)
              if (item.stageId == stage.id) item,
          ];

    if (wide) {
      return KanbanColumns(
        count: effectiveStages.length,
        builder: (context, index) {
          final stage = effectiveStages[index];
          return _Column(
            scrollable: true,
            stage: stage,
            stages: stageList,
            items: inStage(stage),
            onOpen: onOpen,
            onMove: onMove,
          );
        },
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        for (final stage in effectiveStages)
          _Column(
            stage: stage,
            stages: stageList,
            items: stage.id == '__orphan__'
                ? orphans
                : [
                    for (final item in items)
                      if (item.stageId == stage.id) item,
                  ],
            onOpen: onOpen,
            onMove: onMove,
          ),
      ],
    );
  }
}

class _EmptyStages extends StatelessWidget {
  const _EmptyStages({
    required this.canWrite,
    required this.canSeed,
    required this.seeding,
    required this.onSeed,
  });

  final bool canWrite;
  final bool canSeed;
  final bool seeding;
  final VoidCallback onSeed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sin etapas',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'El pipeline usa las etapas de la sucursal, de Prospección a Perdida.',
              ),
              if (canSeed) ...[
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: seeding ? null : onSeed,
                  child: Text(
                    seeding ? 'Creando etapas...' : 'Crear etapas de agua',
                  ),
                ),
              ] else if (canWrite) ...[
                const SizedBox(height: 16),
                const Text('Pide al Líder que cree las etapas.'),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Column extends StatelessWidget {
  const _Column({
    required this.stage,
    required this.stages,
    required this.items,
    required this.onOpen,
    required this.onMove,
    this.scrollable = false,
  });

  final OpportunityStageItem stage;
  final List<OpportunityStageItem> stages;
  final List<OpportunityItem> items;
  final ValueChanged<String> onOpen;
  final void Function(String id, String stageId)? onMove;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final color = colorFromHex(stage.color);
    final total = items.fold<double>(0, (acc, e) => acc + e.estimatedValue);
    final canAcceptDrop = onMove != null && stage.id != '__orphan__';
    final closed = stage.isClosed || stage.id == '__orphan__';
    final stats = stageStatsOf(
      items,
      stage.probability,
      DateTime.now(),
      closed: closed,
    );

    return KanbanColumn<OpportunityItem>(
      title: stage.name,
      color: color,
      trailing: stage.id != '__orphan__'
          ? '${stage.probability.round()}%'
          : null,
      summary:
          '${items.length} ${items.length == 1 ? 'negocio' : 'negocios'} · ${clp(total)}',
      emptyText: 'Sin oportunidades',
      indicators: _StageIndicators(
        stats: stats,
        color: color,
        showWeighted: !closed && stats.count > 0 && stage.probability < 100,
      ),
      scrollable: scrollable,
      canAccept: (item) => canAcceptDrop && item.stageId != stage.id,
      onAccept: (item) => onMove!(item.id, stage.id),
      children: [
        for (final item in items)
          _DealCard(
            item: item,
            stages: stages,
            stageColor: color,
            onTap: () => onOpen(item.id),
            onMove: onMove,
          ),
      ],
    );
  }
}

/// Deal card styled 1:1 after `nereus_smarthydro/src/routes/crm.tsx`
/// (`rounded-xl border border-line bg-surface p-3 shadow-sm`).
class _DealCard extends StatelessWidget {
  const _DealCard({
    required this.item,
    required this.stages,
    required this.stageColor,
    required this.onTap,
    required this.onMove,
  });

  final OpportunityItem item;
  final List<OpportunityStageItem> stages;
  final Color stageColor;
  final VoidCallback onTap;
  final void Function(String id, String stageId)? onMove;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? NereusTokens.darkMuted : NereusTokens.inkMuted;
    final who = item.clientName;
    final others = [
      for (final stage in stages)
        if (stage.id != item.stageId) stage,
    ];
    final now = DateTime.now();
    final closedDeal = item.isWon || item.isLost;
    final health = closedDeal ? DealHealth.ok : dealHealthOf(item, now);
    final closeLate = dealCloseLate(item, now);
    final red = NereusTokens.readable(context, NereusTokens.danger);
    final card = GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      semanticLabel: item.title,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(
                color: health == DealHealth.overdue
                    ? red
                    : stageColor.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      if (onMove != null && others.isNotEmpty)
                        PopupMenuButton<String>(
                          tooltip: 'Mover de etapa',
                          onSelected: (stageId) => onMove!(item.id, stageId),
                          itemBuilder: (context) => [
                            for (final stage in others)
                              PopupMenuItem(
                                value: stage.id,
                                child: Text(stage.name),
                              ),
                          ],
                          child: Icon(Icons.more_horiz, size: 18, color: muted),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  if (who != null && who.isNotEmpty)
                    _DealLine(icon: KildeIcons.company, text: who, dark: dark),
                  if (item.assignedToName != null &&
                      item.assignedToName!.isNotEmpty)
                    _DealLine(
                      icon: KildeIcons.owner,
                      text: item.assignedToName!,
                      dark: dark,
                    ),
                  if ((item.surveyId ?? '').isNotEmpty ||
                      item.quoteCount > 0) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if ((item.surveyId ?? '').isNotEmpty)
                          _DealTag(
                            icon: KildeIcons.survey,
                            label: 'Levantamiento',
                            color: NereusTokens.readable(
                              context,
                              NereusTokens.hydroBlue,
                            ),
                          ),
                        if (item.quoteCount > 0) ...[
                          QuoteStatusChip(
                            status: item.latestQuoteStatus ?? '',
                          ),
                          if (item.quoteCount > 1)
                            Text(
                              '${item.quoteCount} cotizaciones',
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                        ],
                      ],
                    ),
                  ],
                  const SizedBox(height: 6),
                  if (closedDeal)
                    const SizedBox.shrink()
                  else if (health == DealHealth.noAction)
                    _DealLine(
                      icon: KildeIcons.alert,
                      text: 'Sin próxima acción',
                      dark: dark,
                      color: NereusTokens.readable(context, NereusTokens.amber),
                    )
                  else
                    _DealLine(
                      icon: health == DealHealth.overdue
                          ? KildeIcons.alert
                          : KildeIcons.due,
                      text: health == DealHealth.overdue
                          ? '${item.nextActionLabel}'
                          : 'Próxima: ${item.nextActionLabel}',
                      dark: dark,
                      color: health == DealHealth.overdue ? red : null,
                    ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        item.estimatedValue > 0
                            ? clp(item.estimatedValue)
                            : 'Sin valor',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: item.estimatedValue > 0 ? null : muted,
                        ),
                      ),
                      if (item.expectedCloseDate != null) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            closeLate
                                ? 'Cierre atrasado'
                                : 'Cierre ${NereusFormat.date(item.expectedCloseDate)}',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: closeLate ? red : muted,
                              fontWeight: closeLate ? FontWeight.w700 : null,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (onMove == null || context.screenWidth < 960) return card;
    return Draggable<OpportunityItem>(
      data: item,
      affinity: Axis.horizontal,
      feedback: Material(
        color: Colors.transparent,
        child: SizedBox(width: 272, child: Opacity(opacity: 0.92, child: card)),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: card),
      child: card,
    );
  }
}

class _DealLine extends StatelessWidget {
  const _DealLine({
    required this.icon,
    required this.text,
    required this.dark,
    this.color,
  });

  final IconData icon;
  final String text;
  final bool dark;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tone = color ?? (dark ? NereusTokens.darkInk : NereusTokens.navy);
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: [
          Icon(icon, size: 14, color: tone.withValues(alpha: 0.75)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, height: 1.35, color: tone),
            ),
          ),
        ],
      ),
    );
  }
}

class _DealTag extends StatelessWidget {
  const _DealTag({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Chips bajo el título de la etapa: ponderado y oportunidades que piden
/// atención (sin próxima acción / acción vencida).
class _StageIndicators extends StatelessWidget {
  const _StageIndicators({
    required this.stats,
    required this.color,
    required this.showWeighted,
  });

  final StageStats stats;
  final Color color;
  final bool showWeighted;

  @override
  Widget build(BuildContext context) {
    final chips = <Widget>[
      if (showWeighted)
        _DealTag(
          icon: KildeIcons.discount,
          label: 'Pond. ${clp(stats.weighted)}',
          color: NereusTokens.readable(context, color),
        ),
      if (stats.overdue > 0)
        _DealTag(
          icon: KildeIcons.alert,
          label: '${stats.overdue} vencida${stats.overdue == 1 ? '' : 's'}',
          color: NereusTokens.readable(context, NereusTokens.danger),
        ),
      if (stats.noAction > 0)
        _DealTag(
          icon: KildeIcons.due,
          label: '${stats.noAction} sin acción',
          color: NereusTokens.readable(context, NereusTokens.amber),
        ),
    ];
    if (chips.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 6, runSpacing: 4, children: chips);
  }
}
