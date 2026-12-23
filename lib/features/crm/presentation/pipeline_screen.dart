import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/access.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/breakpoints.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/theme/kilde_icons.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/presentation/quote_status_chip.dart';
import 'package:nereus_app/core/widgets/async_body.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/core/widgets/page_header.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/presentation/stage_derivation_dialog.dart';
import 'package:nereus_app/features/crm/domain/pipeline_fields.dart';
import 'package:nereus_app/features/crm/presentation/kanban_column.dart';
import 'package:nereus_app/features/crm/presentation/pipeline_columns.dart';
import 'package:nereus_app/features/crm/presentation/pipeline_filters.dart';
import 'package:nereus_app/features/crm/presentation/deal_to_survey.dart';
import 'package:nereus_app/features/crm/presentation/pipeline_flow.dart';
import 'package:nereus_app/features/crm/presentation/date_range_button.dart';
import 'package:nereus_app/features/crm/domain/deal_survey_progress.dart';
import 'package:nereus_app/features/crm/presentation/deal_to_quote.dart';
import 'package:nereus_app/features/crm/presentation/deal_to_tech_meeting.dart';
import 'package:nereus_app/features/crm/presentation/pipeline_agenda.dart';
import 'package:nereus_app/features/fichas/providers/fichas_provider.dart';
import 'package:nereus_app/features/crm/presentation/pipeline_indicators_view.dart';
import 'package:nereus_app/features/crm/presentation/pipeline_map.dart';
import 'package:nereus_app/features/crm/presentation/lead_file_search.dart';
import 'package:nereus_app/features/crm/presentation/prospectos_screen.dart'
    show PipelineCalendarView;
import 'package:nereus_app/core/widgets/water_tabs.dart';
import 'package:nereus_app/features/crm/domain/lead_date_range.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/features/crm/domain/lead_board.dart';
import 'package:nereus_app/features/crm/domain/pipeline_indicators.dart';
import 'package:nereus_app/features/crm/presentation/opportunity_actions.dart';
import 'package:nereus_app/features/crm/presentation/kilde_flow.dart';
import 'package:nereus_app/features/crm/presentation/report_export.dart';
import 'package:nereus_app/features/crm/domain/pipeline_report.dart';
import 'package:nereus_app/features/crm/presentation/pipeline_new_deal.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';
import 'package:nereus_app/features/crm/providers/crm_refresh.dart';
import 'package:nereus_app/features/crm/providers/pipeline_ui_state.dart';
import 'package:nereus_app/features/crm/providers/sector_providers.dart';
import 'package:nereus_app/features/crm/presentation/stage_tasks_gate.dart';

export 'pipeline_columns.dart' show pipelineColumnLayout;

part 'pipeline_board.dart';

class PipelineScreen extends ConsumerStatefulWidget {
  const PipelineScreen({super.key, this.clientId, this.vista});

  final String? clientId;

  /// Vista activa según `?vista=` (kanban o indicadores).
  final String? vista;

  @override
  ConsumerState<PipelineScreen> createState() => _PipelineScreenState();
}

class _PipelineScreenState extends ConsumerState<PipelineScreen> {
  final _searchCtrl = TextEditingController();
  var _query = '';
  var _hideClosed = false;
  var _seeding = false;
  var _showHidden = false;
  var _filter = const PipelineFilter();
  var _range = LeadDateRange.all;
  var _kanbanOffset = 0.0;
  late var _view = PipelineView.parse(widget.vista);

  @override
  void initState() {
    super.initState();
    // Al volver de una oportunidad, el Pipeline queda como estaba. Filtrado
    // por cliente es otra vista: parte limpia.
    if (widget.clientId != null) return;
    final saved = ref.read(pipelineUiProvider);
    _query = saved.query;
    _searchCtrl.text = saved.query;
    _filter = saved.filter;
    _range = saved.range;
    _hideClosed = saved.hideClosed;
    _showHidden = saved.showHidden;
    _kanbanOffset = saved.kanbanOffset;
    if (widget.vista == null) _view = PipelineView.parse(saved.view);
  }

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _remember();
  }

  void _remember() {
    if (widget.clientId != null) return;
    // En un microtask: el tablero avisa su posición también mientras se
    // construye, y ahí no se puede tocar un provider.
    Future.microtask(() {
      if (!mounted) return;
      ref
          .read(pipelineUiProvider.notifier)
          .save(
            PipelineUiState(
              view: _view.slug,
              query: _query,
              filter: _filter,
              range: _range,
              hideClosed: _hideClosed,
              showHidden: _showHidden,
              kanbanOffset: _kanbanOffset,
            ),
          );
    });
  }

  @override
  void didUpdateWidget(PipelineScreen old) {
    super.didUpdateWidget(old);
    if (old.vista != widget.vista) _view = PipelineView.parse(widget.vista);
  }

  void _goView(PipelineView view) {
    setState(() => _view = view);
    final router = GoRouter.maybeOf(context);
    if (router != null &&
        router.routeInformationProvider.value.uri.path == '/pipeline') {
      final client = widget.clientId;
      context.go(
        '/pipeline?vista=${view.slug}${client == null ? '' : '&client=$client'}',
      );
    }
  }

  Future<void> _help() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Cómo leer el Pipeline'),
      content: const SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _HelpLine(
              'Etapas',
              'Cada columna es una etapa con su probabilidad de cierre. '
                  'Arrastra una tarjeta o usa el menú ⋯ para moverla.',
            ),
            _HelpLine(
              'Ponderado',
              'Valor de la etapa por su probabilidad: lo que se espera cerrar.',
            ),
            _HelpLine(
              'Alertas',
              'Vencida: la próxima acción ya pasó. Sin acción: no hay nada '
                  'agendado. Cierre atrasado: la fecha estimada ya pasó.',
            ),
            _HelpLine(
              'Rango de fechas',
              'Filtra por la fecha en que se creó la oportunidad.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Entendido'),
        ),
      ],
    ),
  );

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    ref.invalidate(opportunityStagesProvider);
    refreshCrm(ref);
  }

  Future<void> _moveDeal(String id, String stageId) async {
    final stages = ref.read(opportunityStagesProvider).value ?? const [];
    final deal =
        (ref.read(opportunitiesProvider(clientId: widget.clientId)).value ??
                const <OpportunityItem>[])
            .where((d) => d.id == id)
            .firstOrNull;
    // De Prospección a Levantamiento: se asigna quién y cuándo, y la ficha.
    if (deal != null) {
      final target = surveyTargetStage(stages, deal);
      if (target != null && target.id == stageId) {
        if (await showPassToSurvey(context, deal: deal, target: target)) {
          await _reload();
        }
        return;
      }
    }
    if (deal != null) {
      final tech = techMeetingTarget(stages, deal, stageId);
      if (tech != null) {
        if (await showPassToTechMeeting(
          context,
          ref,
          deal: deal,
          target: tech,
        )) {
          await _reload();
        }
        return;
      }
    }
    if (deal != null) {
      final quoteTarget = quoteTargetStage(stages, deal);
      if (quoteTarget != null && quoteTarget.id == stageId) {
        if (await showPassToQuote(
          context,
          ref,
          deal: deal,
          target: quoteTarget,
        )) {
          await _reload();
        }
        return;
      }
      if (movingToQuoteOrBeyond(stages, stageId)) {
        final surveys = await ref.read(levantamientoRepositoryProvider).list();
        if (surveyMissing(deal, surveys)) {
          if (mounted) {
            await showNoSurveyDialog(context, deal: deal, surveys: surveys);
          }
          return;
        }
      }
    }
    String? lostReasonId;
    if (movingToLost(stages, stageId)) {
      final reasons = await ref.read(lostReasonsProvider.future);
      if (!mounted) return;
      lostReasonId = await askLostReason(context, reasons);
      if (lostReasonId == null || lostReasonId.isEmpty) return;
    }
    try {
      if (!mounted) return;
      final moved = await moveDealOrAsk(
        context,
        ref.read(crmRepositoryProvider),
        id: id,
        stageId: stageId,
        lostReasonId: lostReasonId,
      );
      if (moved) await _reload();
    } on Object catch (error) {
      if (mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _seed() async {
    if (_seeding) return;
    setState(() => _seeding = true);
    try {
      await ref.read(crmRepositoryProvider).seedWaterStages();
      await _reload();
    } on Object catch (error) {
      if (mounted) showFriendlyError(context, error);
    } finally {
      if (mounted) setState(() => _seeding = false);
    }
  }

  /// Vistas distintas del Kanban. Aplican los filtros del panel y el rango de
  /// fechas; las de etapas ocultas quedan fuera salvo "Mostrar ocultas".
  Widget _otherView({
    required List<OpportunityStageItem> stageList,
    required List<OpportunityStageItem> shownStages,
    required List<OpportunityItem> inRange,
    required List<OpportunityItem> matching,
    required Set<String> hidden,
  }) {
    List<OpportunityItem> visible(List<OpportunityItem> source) => [
      for (final item in source)
        if (_showHidden || !hidden.contains(item.stageId)) item,
    ];
    void open(String id) => context.go('/pipeline/$id');
    switch (_view) {
      case PipelineView.indicators:
        return PipelineIndicatorsView(
          // Igual que el Kanban: sin las etapas ocultas (Captación).
          items: visible(_filter.apply(inRange)),
          stages: shownStages,
          onOpen: open,
        );
      case PipelineView.calendar:
        return PipelineCalendarView(
          items: visible(_filter.apply(inRange)),
          onOpen: open,
        );
      case PipelineView.map:
        return PipelineMapView(
          items: visible(_filter.apply(inRange)),
          stages: stageList,
          onOpen: open,
        );
      case PipelineView.agenda:
        return PipelineAgendaView(
          items: visible(matching),
          stages: stageList,
          onOpen: open,
        );
      case PipelineView.kanban:
        return const SizedBox.shrink();
    }
  }

  /// Un archivo hallado en el visor: abre la oportunidad de ese prospecto o,
  /// si no la tiene, el prospecto.
  void _openLeadFile(String leadId, List<OpportunityItem> items) {
    final deal = items.where((d) => d.leadId == leadId).firstOrNull;
    context.go(
      deal != null ? '/pipeline/${deal.id}' : '/prospectos?lead=$leadId',
    );
  }

  @override
  Widget build(BuildContext context) {
    final access = Access(ref.watch(sessionProvider).value);
    final canWrite = access.canWrite(NereusModules.customers);
    final role = ref.watch(sessionProvider).value?.currentBranch?.roleCode;
    final canSeed = canWrite && (role == null || kildeSeesTeam(role));
    final stages = ref.watch(opportunityStagesProvider);
    final deals = ref.watch(opportunitiesProvider(clientId: widget.clientId));
    final summary = ref.watch(crmSummaryProvider).value;
    final wide = context.screenWidth >= 960;
    final stageList = stages.value ?? const <OpportunityStageItem>[];
    final allItems = deals.value ?? const <OpportunityItem>[];
    final loading = stages.isLoading || deals.isLoading;
    final failed = stages.hasError || deals.hasError;

    final inRange = dealsCreatedIn(allItems, _range);
    final needle = _query.trim().toLowerCase();
    final filteredItems = [
      for (final item in inRange)
        if (!_hideClosed || (!item.isWon && !item.isLost))
          if (needle.isEmpty ||
              item.title.toLowerCase().contains(needle) ||
              (item.clientName?.toLowerCase().contains(needle) ?? false))
            item,
    ];

    final hidden = {
      for (final stage in stageList)
        if (!stage.isVisible) stage.id,
    };
    final shownStages = [
      for (final stage in stageList)
        if (_showHidden || stage.isVisible) stage,
    ];
    final matching = _filter.apply(filteredItems);
    final hiddenDeals = matching
        .where((i) => hidden.contains(i.stageId))
        .length;
    // Las de una etapa oculta no deben caer en "Sin etapa asignada".
    final shownItems = [
      for (final item in matching)
        if (_showHidden || !hidden.contains(item.stageId)) item,
    ];
    final toggles = (hideClosed: _hideClosed, showHidden: _showHidden);
    final kanban = _view == PipelineView.kanban;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          PageHeader(
            kicker: 'Venta / Pipeline / ${_view.label}',
            title: 'Pipeline',
            subtitle: widget.clientId == null
                ? 'Oportunidades por etapa: contacto, terreno, propuesta y cierre'
                : 'Oportunidades asociadas a este cliente',
            actions: [
              IconButton(
                tooltip: 'Ayuda: etapas, ponderado y alertas',
                onPressed: _help,
                icon: const Icon(Icons.help_outline_rounded),
              ),
              if (canManageEditGrants(role) && stageList.isNotEmpty)
                IconButton(
                  tooltip: 'Etapas que permiten derivar casos',
                  onPressed: () =>
                      showStageDerivationDialog(context, stages: stageList),
                  icon: const Icon(Icons.swap_horiz),
                ),
              if (canWrite)
                FilledButton.icon(
                  onPressed: () async {
                    if (await startNewDeal(context, ref)) {
                      await _reload();
                    }
                  },
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(
                    context.isCompact ? 'Nueva' : 'Nueva oportunidad',
                  ),
                ),
              if (widget.clientId != null)
                OutlinedButton.icon(
                  onPressed: () => context.go('/pipeline'),
                  icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
                  label: const Text('Ver todas'),
                ),
            ],
          ),
          if (stageList.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: WaterTabs<PipelineView>(
                      selected: _view,
                      onChanged: _goView,
                      items: const [
                        WaterTabItem(
                          value: PipelineView.kanban,
                          label: 'Kanban',
                          icon: KildeIcons.kanban,
                        ),
                        WaterTabItem(
                          value: PipelineView.indicators,
                          label: 'Indicadores',
                          icon: KildeIcons.indicators,
                        ),
                        WaterTabItem(
                          value: PipelineView.calendar,
                          label: 'Calendario',
                          icon: KildeIcons.calendar,
                        ),
                        WaterTabItem(
                          value: PipelineView.map,
                          label: 'Mapa',
                          icon: KildeIcons.map,
                        ),
                        WaterTabItem(
                          value: PipelineView.agenda,
                          label: 'Agenda',
                          icon: KildeIcons.agenda,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Buscar archivos',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => showLeadFileSearch(
                      context,
                      onOpenLead: (leadId) => _openLeadFile(leadId, allItems),
                    ),
                    icon: const Icon(Icons.folder_open_outlined, size: 20),
                  ),
                ],
              ),
            ),
          if (stageList.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (kanban || _view == PipelineView.agenda)
                        SizedBox(
                          width: context.isCompact ? double.infinity : 340,
                          height: 40,
                          child: TextField(
                            controller: _searchCtrl,
                            onChanged: (v) => setState(() => _query = v),
                            style: const TextStyle(fontSize: 13),
                            decoration: InputDecoration(
                              hintText: context.isCompact
                                  ? 'Buscar...'
                                  : 'Buscar por oportunidad o cliente...',
                              prefixIcon: const Icon(
                                KildeIcons.search,
                                size: 16,
                              ),
                              suffixIcon: _searchCtrl.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.close, size: 15),
                                      onPressed: () => setState(() {
                                        _searchCtrl.clear();
                                        _query = '';
                                      }),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      PipelineFilterButton(
                        filter: _filter,
                        toggles: toggles,
                        hiddenStages: hidden.length,
                        hiddenDeals: hiddenDeals,
                        onChanged: (f) => setState(() => _filter = f),
                        onToggles: (t) => setState(() {
                          _hideClosed = t.hideClosed;
                          _showHidden = t.showHidden;
                        }),
                      ),
                      DateRangeButton(
                        range: _range,
                        today: DateTime.now(),
                        onChanged: (range) => setState(() => _range = range),
                      ),
                      if (_view == PipelineView.indicators)
                        ExportButton(
                          enabled: inRange.isNotEmpty,
                          onExport: (format) {
                            final now = DateTime.now();
                            final sectors =
                                ref.read(sectorsProvider).value ??
                                const <Sector>[];
                            final report = pipelineReport(
                              PipelineIndicators(
                                [
                                  for (final item in _filter.apply(inRange))
                                    if (_showHidden ||
                                        !hidden.contains(item.stageId))
                                      item,
                                ],
                                shownStages,
                                now: now,
                                sectorNames: {
                                  for (final s in sectors) s.id: s.name,
                                },
                              ),
                              rangeLabel: _range.isAll
                                  ? 'Todas las fechas'
                                  : _range.label,
                              now: now,
                            );
                            return saveReport(context, report, format);
                          },
                        ),
                    ],
                  ),
                  PipelineActiveFilters(
                    filter: _filter,
                    toggles: toggles,
                    onChanged: (f) => setState(() => _filter = f),
                    onToggles: (t) => setState(() {
                      _hideClosed = t.hideClosed;
                      _showHidden = t.showHidden;
                    }),
                  ),
                ],
              ),
            ),
          if (stageList.isNotEmpty && kanban)
            SizedBox(
              width: double.infinity,
              child: _PipelineMetricsBar(
                stages: stageList,
                items: inRange,
                summary: summary,
              ),
            ),
          if (stageList.isNotEmpty && kanban)
            PipelineFlowRibbon(stages: shownStages, items: shownItems),
          Expanded(
            child: stageList.isNotEmpty && _view != PipelineView.kanban
                ? _otherView(
                    stageList: stageList,
                    shownStages: shownStages,
                    inRange: inRange,
                    matching: matching,
                    hidden: hidden,
                  )
                : _PipelineBody(
                    kanbanOffset: _kanbanOffset,
                    onKanbanOffset: (v) {
                      _kanbanOffset = v;
                      _remember();
                    },
                    wide: wide,
                    loading: loading,
                    failed: failed,
                    seeding: _seeding,
                    stageError: stages.error,
                    dealError: deals.error,
                    stageList: shownStages,
                    items: shownItems,
                    canWrite: canWrite,
                    canSeed: canSeed,
                    onRetry: _reload,
                    onSeed: _seed,
                    onOpen: (id) => context.go('/pipeline/$id'),
                    onMove: canWrite ? _moveDeal : null,
                    onChanged: _reload,
                  ),
          ),
        ],
      ),
    );
  }
}

/// Vistas del Pipeline (pestañas bajo el título).
enum PipelineView {
  kanban('Kanban', 'kanban'),
  indicators('Indicadores', 'indicadores'),
  calendar('Calendario', 'calendario'),
  map('Mapa', 'mapa'),
  agenda('Agenda', 'agenda');

  const PipelineView(this.label, this.slug);

  final String label;

  /// Valor del parámetro `vista` de la URL.
  final String slug;

  static PipelineView parse(String? slug) => values.firstWhere(
    (v) => v.slug == slug,
    orElse: () => PipelineView.kanban,
  );
}

class _HelpLine extends StatelessWidget {
  const _HelpLine(this.title, this.body);

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 2),
          Text(body),
        ],
      ),
    );
  }
}

class _PipelineMetricsBar extends StatelessWidget {
  const _PipelineMetricsBar({
    required this.stages,
    required this.items,
    required this.summary,
  });

  final List<OpportunityStageItem> stages;
  final List<OpportunityItem> items;
  final CrmDashboardSummary? summary;

  @override
  Widget build(BuildContext context) {
    final ind = PipelineIndicators(items, stages);
    final conversion = ind.conversion;
    final attention = ind.needAttention.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          spacing: 10,
          children: [
            _MetricPill(
              label: 'En juego',
              value: clp(ind.openValue),
              accent: NereusTokens.navy,
            ),
            _MetricPill(
              label: 'Ponderado',
              value: clp(ind.weighted),
              accent: NereusTokens.hydroBlue,
            ),
            _MetricPill(
              label: 'Ganadas (${ind.won.length})',
              value: clp(ind.wonValue),
              accent: NereusTokens.emerald,
            ),
            _MetricPill(
              label: 'Conversión',
              value: conversion == null ? '—' : '${conversion.round()}%',
              accent: NereusTokens.lagoon,
            ),
            _MetricPill(
              label: 'Requieren atención',
              value: '$attention',
              accent: attention > 0
                  ? NereusTokens.status(context, NereusTokens.danger)
                  : NereusTokens.emerald,
            ),
            if (summary != null)
              _MetricPill(
                label: 'Seguimientos hoy',
                value: '${summary!.activitiesDueToday}',
                accent: NereusTokens.amber,
              ),
          ],
        ),
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? NereusTokens.darkPanel : NereusTokens.surface;
    final line = dark ? NereusTokens.darkLine : NereusTokens.line;
    final muted = dark ? NereusTokens.darkMuted : NereusTokens.inkMuted;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(NereusTokens.radiusLg),
        border: Border.all(color: line),
        boxShadow: dark ? NereusTokens.elevation2 : NereusTokens.elevation1,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
              color: muted,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: NereusTokens.readable(context, accent),
            ),
          ),
        ],
      ),
    );
  }
}
