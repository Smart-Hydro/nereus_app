part of 'prospectos_screen.dart';

/// Pestaña Indicadores: mini tablero sobre los prospectos del rango. Cada
/// gráfico se calcula con el filtro cruzado de los demás. Tocar una barra,
/// etapa o semana abre el panel con sus prospectos.
class _IndicatorsView extends ConsumerStatefulWidget {
  const _IndicatorsView({
    required this.range,
    required this.leads,
    required this.onOpenLead,
  });

  final LeadDateRange range;
  final List<LeadItem> leads;
  final ValueChanged<String> onOpenLead;

  @override
  ConsumerState<_IndicatorsView> createState() => _IndicatorsViewState();
}

class _IndicatorsViewState extends ConsumerState<_IndicatorsView> {
  IndicatorFilter? _active;

  /// Prospectos del rango filtrados por el filtro cruzado, excepto el de
  /// [dim] (para que su propio gráfico muestre todos sus grupos).
  LeadIndicators _scopeFor(IndicatorDim? dim, DateTime now) {
    final active = _active;
    if (active == null || active.dim == dim) {
      return LeadIndicators(widget.leads, now: now);
    }
    final all = LeadIndicators(widget.leads, now: now);
    return LeadIndicators(all.leadsFor(active), now: now);
  }

  void _selectGroup(String title, IndicatorFilter filter) {
    setState(() => _active = filter);
    showIndicatorGroupPanel(
      context,
      title: title,
      leads: LeadIndicators(widget.leads).leadsFor(filter),
      onOpenLead: widget.onOpenLead,
    );
  }

  void _openBar(IndicatorBar bar) => _selectGroup(
    '${_dimTitle(bar.dim)}: ${bar.label}',
    bar.filter,
  );

  void _openStage(IndicatorStage stage) => _selectGroup(
    'Embudo: ${stage.label}',
    IndicatorFilter(
      dim: IndicatorDim.funnel,
      key: stage.key,
      label: stage.label,
    ),
  );

  void _openWeek(IndicatorWeek week) {
    final end = week.start.add(const Duration(days: 7));
    final leads = [
      for (final lead in widget.leads)
        if (lead.createdAt != null &&
            !lead.createdAt!.toLocal().isBefore(week.start) &&
            lead.createdAt!.toLocal().isBefore(end))
          lead,
    ];
    showIndicatorGroupPanel(
      context,
      title: 'Creados la semana del ${NereusFormat.dateOf(week.start)}',
      leads: leads,
      onOpenLead: widget.onOpenLead,
    );
  }

  void _openOverdue() {
    final now = DateTime.now();
    final base = LeadIndicators(widget.leads, now: now);
    showIndicatorGroupPanel(
      context,
      title: 'Vencidos',
      leads: [
        for (final lead in base.openRequirements)
          if (leadRequirementOverdue(lead, now: now)) lead,
      ],
      onOpenLead: widget.onOpenLead,
    );
  }

  static String _dimTitle(IndicatorDim dim) => switch (dim) {
    IndicatorDim.funnel => 'Embudo',
    IndicatorDim.source => 'Origen',
    IndicatorDim.owner => 'Responsable',
    IndicatorDim.priority => 'Urgencia',
    IndicatorDim.stage => 'Estado',
    IndicatorDim.age => 'Antigüedad',
  };

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final animate = !MediaQuery.disableAnimationsOf(context);
    final summary = ref.watch(weeklySummaryProvider(30));
    final s = summary.value;
    final base = LeadIndicators(widget.leads, now: now);
    final active = _active;
    final muted = inkOf(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        Wrap(
          spacing: 28,
          runSpacing: 16,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            KpiRing(
              percent: base.conversionPct,
              label: 'Tasa de conversión',
              caption: 'Rango seleccionado',
            ),
            KpiRing(
              percent: s?.contactedWithin48hPct,
              label: 'Contactados en 48 h',
              caption: 'Últimos 30 días (resumen)',
            ),
            KpiFigure(
              value: '${base.total}',
              label: 'Prospectos',
              help: 'Prospectos creados en el rango.',
            ),
            KpiFigure(
              value: '${base.openRequirements.length}',
              label: 'Requerimientos abiertos',
              help: 'Prospectos con requerimiento que aún no se cierra.',
            ),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: base.overdueCount == 0 ? null : _openOverdue,
              child: KpiFigure(
                value: '${base.overdueCount}',
                label: 'Vencidos',
                help: 'Requerimientos con fecha comprometida ya pasada.',
                alert: base.overdueCount > 0,
              ),
            ),
          ],
        ),
        if (summary.hasError && s == null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text('No pudimos cargar el resumen de 30 días.'),
                ),
                TextButton(
                  onPressed: () => ref.invalidate(weeklySummaryProvider(30)),
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        if (active != null) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Filtrando por ',
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                    InputChip(
                      label: Text(
                        '${_dimTitle(active.dim)}: ${active.label}',
                      ),
                      onDeleted: () => setState(() => _active = null),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _active = null),
                child: const Text('Limpiar filtro'),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        IndicatorGrid(
          children: [
            IndicatorCard(
              title: 'Embudo',
              note: 'Toca una etapa para ver sus prospectos.',
              child: FunnelBars(
                stages: _scopeFor(IndicatorDim.funnel, now).funnel,
                active: active,
                animate: animate,
                onTap: _openStage,
              ),
            ),
            IndicatorCard(
              title: 'Evolución semanal',
              note:
                  'Últimas 8 semanas. Toca una semana para ver sus prospectos.',
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WeeklyColumns(
                    weeks: _scopeFor(null, now).weekly(),
                    animate: animate,
                    onWeek: _openWeek,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Ganados en el rango: ${base.convertedCount} '
                    '(sin fecha por semana).',
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                ],
              ),
            ),
            IndicatorCard(
              title: 'Por origen',
              child: IndicatorBarList(
                bars: _scopeFor(IndicatorDim.source, now).bars(
                  IndicatorDim.source,
                ),
                active: active,
                animate: animate,
                onTap: _openBar,
              ),
            ),
            IndicatorCard(
              title: 'Por responsable',
              child: IndicatorBarList(
                bars: _scopeFor(IndicatorDim.owner, now).bars(
                  IndicatorDim.owner,
                ),
                active: active,
                animate: animate,
                onTap: _openBar,
              ),
            ),
            IndicatorCard(
              title: 'Por urgencia',
              child: IndicatorBarList(
                bars: _scopeFor(IndicatorDim.priority, now).bars(
                  IndicatorDim.priority,
                ),
                active: active,
                animate: animate,
                onTap: _openBar,
              ),
            ),
            IndicatorCard(
              title: 'Por etapa',
              child: IndicatorBarList(
                bars: _scopeFor(IndicatorDim.stage, now).bars(
                  IndicatorDim.stage,
                ),
                active: active,
                animate: animate,
                onTap: _openBar,
              ),
            ),
            IndicatorCard(
              title: 'Antigüedad de requerimientos abiertos',
              note: 'Días desde el último requerimiento o desde la creación.',
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IndicatorBarList(
                    bars: _scopeFor(IndicatorDim.age, now).ageBars(),
                    active: active,
                    animate: animate,
                    onTap: _openBar,
                    emptyText: 'No hay requerimientos abiertos en el rango.',
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: base.overdueCount == 0 ? null : _openOverdue,
                    child: Text('Ver vencidos (${base.overdueCount})'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
