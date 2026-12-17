part of 'prospectos_screen.dart';

/// Pestaña Indicadores: tablero de estadísticas sobre los prospectos del rango.
/// Tocar una cifra, barra, etapa o semana abre el detalle con los prospectos
/// que la componen y cómo se calcula. No cambia los demás gráficos.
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
  /// Grupo cuyo detalle está abierto: se resalta mientras el panel está visible.
  IndicatorFilter? _selected;

  Future<void> _showDetail({
    required String title,
    required List<LeadItem> leads,
    required String definition,
    IndicatorFilter? mark,
  }) async {
    setState(() => _selected = mark);
    await showIndicatorGroupPanel(
      context,
      title: title,
      leads: leads,
      definition: definition,
      total: widget.leads.length,
      onOpenLead: widget.onOpenLead,
    );
    if (mounted) setState(() => _selected = null);
  }

  void _openBar(IndicatorBar bar) => _showDetail(
    title: '${_dimTitle(bar.dim)}: ${bar.label}',
    leads: LeadIndicators(widget.leads).leadsFor(bar.filter),
    definition: _dimDefinition(bar.dim),
    mark: bar.filter,
  );

  void _openStage(IndicatorStage stage) => _showDetail(
    title: 'Embudo: ${stage.label}',
    leads: LeadIndicators(widget.leads).leadsFor(
      IndicatorFilter(
        dim: IndicatorDim.funnel,
        key: stage.key,
        label: stage.label,
      ),
    ),
    definition: _stageDefinition(stage.key),
    mark: IndicatorFilter(
      dim: IndicatorDim.funnel,
      key: stage.key,
      label: stage.label,
    ),
  );

  void _openWeek(IndicatorWeek week) {
    final end = week.start.add(const Duration(days: 7));
    _showDetail(
      title: 'Creados la semana del ${NereusFormat.dateOf(week.start)}',
      leads: [
        for (final lead in widget.leads)
          if (lead.createdAt != null &&
              !lead.createdAt!.toLocal().isBefore(week.start) &&
              lead.createdAt!.toLocal().isBefore(end))
            lead,
      ],
      definition:
          'Prospectos creados entre el lunes y el domingo de esa semana.',
    );
  }

  void _openOverdue() {
    final now = DateTime.now();
    final base = LeadIndicators(widget.leads, now: now);
    _showDetail(
      title: 'Vencidos',
      leads: [
        for (final lead in base.openRequirements)
          if (leadRequirementOverdue(lead, now: now)) lead,
      ],
      definition:
          'Requerimientos abiertos cuya fecha comprometida ya pasó. Se '
          'resuelven registrando el contacto o cerrando el requerimiento.',
    );
  }

  static String _dimTitle(IndicatorDim dim) => switch (dim) {
    IndicatorDim.funnel => 'Embudo',
    IndicatorDim.source => 'Origen',
    IndicatorDim.owner => 'Responsable',
    IndicatorDim.priority => 'Urgencia',
    IndicatorDim.stage => 'Etapa',
    IndicatorDim.age => 'Antigüedad',
  };

  static String _dimDefinition(IndicatorDim dim) => switch (dim) {
    IndicatorDim.source =>
      'Prospectos del rango agrupados por cómo llegaron (origen).',
    IndicatorDim.owner =>
      'Prospectos agrupados por quien atiende el requerimiento o, si no '
          'hay, por su responsable.',
    IndicatorDim.priority =>
      'Prospectos agrupados por la urgencia que se les asignó.',
    IndicatorDim.stage =>
      'Prospectos agrupados por la columna del Kanban en que están hoy.',
    IndicatorDim.age =>
      'Requerimientos abiertos agrupados por los días desde el último '
          'movimiento (último contacto o, si no hay, la creación).',
    IndicatorDim.funnel => '',
  };

  static String _stageDefinition(String key) => switch (key) {
    'all' => 'Todos los prospectos creados en el rango de fechas.',
    'contacted' => 'Prospectos con al menos un contacto registrado.',
    'requirement' => 'Prospectos cuyo último contacto dejó un requerimiento.',
    'opportunity' =>
      'Prospectos con una oportunidad abierta o ya convertidos en cliente.',
    'won' => 'Prospectos convertidos en cliente.',
    _ => '',
  };

  /// Columnas del bloque de gráficos pequeños según el ancho disponible.
  static int _columnsFor(double width) =>
      width >= 1250 ? 5 : (width >= 900 ? 3 : (width >= 600 ? 2 : 1));

  Widget _grid(double width, int cols, List<Widget> kids) {
    const gap = 24.0;
    final cell = (width - gap * (cols - 1)) / cols;
    return Wrap(
      spacing: gap,
      runSpacing: 24,
      children: [for (final k in kids) SizedBox(width: cell, child: k)],
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final animate = !MediaQuery.disableAnimationsOf(context);
    final summary = ref.watch(weeklySummaryProvider(30));
    final s = summary.value;
    final base = LeadIndicators(widget.leads, now: now);
    final selected = _selected;
    final muted = inkOf(context);
    final line = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkLine
        : NereusTokens.line;

    final kpis = <Widget>[
      KpiFigure(
        value: '${base.total}',
        label: 'Prospectos',
        help: 'Creados en el rango.',
        onTap: base.total == 0
            ? null
            : () => _showDetail(
                title: 'Prospectos del rango',
                leads: widget.leads,
                definition:
                    'Todos los prospectos creados en el rango de fechas.',
              ),
      ),
      KpiRing(
        percent: base.conversionPct,
        label: 'Conversión',
        caption: 'Clientes ÷ prospectos',
        size: 72,
        onTap: base.convertedCount == 0
            ? null
            : () => _showDetail(
                title: 'Convertidos en cliente',
                leads: base.convertedLeads,
                definition:
                    'Prospectos convertidos en cliente dividido por todos los '
                    'prospectos del rango.',
              ),
      ),
      KpiFigure(
        value: '${base.openRequirements.length}',
        label: 'Requerimientos abiertos',
        help: 'Con requerimiento sin cerrar.',
        onTap: base.openRequirements.isEmpty
            ? null
            : () => _showDetail(
                title: 'Requerimientos abiertos',
                leads: base.openRequirements,
                definition:
                    'Prospectos con requerimiento que aún no se cierra y que '
                    'siguen en gestión.',
              ),
      ),
      KpiFigure(
        value: '${base.overdueCount}',
        label: 'Vencidos',
        help: 'Fecha comprometida pasada.',
        alert: base.overdueCount > 0,
        onTap: base.overdueCount == 0 ? null : _openOverdue,
      ),
      KpiRing(
        percent: s?.contactedWithin48hPct,
        label: 'Contactados en 48 h',
        caption: 'Últimos 30 días (resumen)',
        size: 72,
      ),
    ];

    return LayoutBuilder(
      builder: (context, box) {
        final inner = box.maxWidth - 32;
        final twoUp = inner >= 900;
        final funnel = IndicatorCard(
          title: 'Embudo',
          help:
              'Cuántos prospectos del rango llegan a cada etapa: contactados, '
              'con requerimiento, con oportunidad y ganados.',
          child: FunnelBars(
            stages: base.funnel,
            active: selected,
            animate: animate,
            onTap: _openStage,
          ),
        );
        final weekly = IndicatorCard(
          title: 'Evolución semanal',
          help:
              'Prospectos creados y contactados en cada una de las últimas 8 '
              'semanas. Los ganados no tienen fecha por semana.',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WeeklyColumns(
                weeks: base.weekly(),
                animate: animate,
                onWeek: _openWeek,
              ),
              const SizedBox(height: 8),
              Text(
                'Ganados en el rango: ${base.convertedCount}.',
                style: TextStyle(fontSize: 11, color: muted),
              ),
            ],
          ),
        );
        Widget bars(String title, IndicatorDim dim, {String? help}) =>
            IndicatorCard(
              title: title,
              help: help ?? _dimDefinition(dim),
              child: IndicatorBarList(
                bars: base.bars(dim),
                active: selected,
                animate: animate,
                onTap: _openBar,
              ),
            );
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            // Franja de cifras clave, de lado a lado y con separadores.
            Wrap(
              spacing: 28,
              runSpacing: 16,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: kpis,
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
                      onPressed: () =>
                          ref.invalidate(weeklySummaryProvider(30)),
                      child: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            Divider(height: 1, color: line.withValues(alpha: 0.6)),
            const SizedBox(height: 20),
            if (twoUp)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: funnel),
                  const SizedBox(width: 32),
                  Expanded(child: weekly),
                ],
              )
            else ...[
              funnel,
              const SizedBox(height: 24),
              weekly,
            ],
            const SizedBox(height: 28),
            _grid(inner, _columnsFor(inner), [
              bars('Por origen', IndicatorDim.source),
              bars('Por responsable', IndicatorDim.owner),
              bars('Por urgencia', IndicatorDim.priority),
              bars('Por etapa', IndicatorDim.stage),
              IndicatorCard(
                title: 'Antigüedad de abiertos',
                help: _dimDefinition(IndicatorDim.age),
                child: IndicatorBarList(
                  bars: base.ageBars(),
                  active: selected,
                  animate: animate,
                  onTap: _openBar,
                  emptyText: 'No hay requerimientos abiertos en el rango.',
                ),
              ),
            ]),
          ],
        );
      },
    );
  }
}
