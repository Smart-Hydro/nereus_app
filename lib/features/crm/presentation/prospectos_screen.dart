import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:nereus_app/features/crm/presentation/case_ownership.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/features/preferences/ui_prefs_feedback.dart';
import 'package:nereus_app/features/preferences/ui_preferences_provider.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/access.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/breakpoints.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/theme/kilde_icons.dart';
import 'package:nereus_app/core/theme/motion.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/skeleton.dart';
import 'package:nereus_app/core/widgets/water_effects.dart';
import 'package:nereus_app/core/widgets/water_tabs.dart';
import 'package:nereus_app/core/widgets/async_body.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/core/widgets/guided_tour.dart';
import 'package:nereus_app/core/widgets/page_header.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/catalog/providers/journey_providers.dart';
import 'package:nereus_app/features/crm/data/crm_repository.dart';
import 'package:nereus_app/features/crm/presentation/lead_business_card.dart';
import 'package:nereus_app/features/crm/presentation/calendar_panels.dart';
import 'package:nereus_app/features/crm/presentation/calendar/calendar_day_agenda_views.dart';
import 'package:nereus_app/features/crm/presentation/calendar/calendar_event_tile.dart';
import 'package:nereus_app/features/crm/presentation/calendar/calendar_google_notice.dart';
import 'package:nereus_app/features/crm/presentation/calendar/calendar_helpers.dart';
import 'package:nereus_app/features/crm/presentation/calendar/calendar_month_grid.dart';
import 'package:nereus_app/features/crm/presentation/calendar/calendar_states.dart';
import 'package:nereus_app/features/crm/presentation/calendar/calendar_toolbar.dart';
import 'package:nereus_app/features/crm/presentation/indicator_charts.dart';
import 'package:nereus_app/features/crm/presentation/contact_channel_field.dart';
import 'package:nereus_app/features/crm/domain/lead_links.dart';
import 'package:nereus_app/features/crm/presentation/google_contacts_dialog.dart';
import 'package:nereus_app/features/crm/domain/contact_channel.dart';
import 'package:nereus_app/features/google/google_calendar.dart';
import 'package:nereus_app/features/google/google_repository.dart';
import 'package:nereus_app/features/crm/presentation/google_calendar_bar.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:nereus_app/features/crm/presentation/date_range_button.dart';
import 'package:nereus_app/features/crm/presentation/indicator_group_panel.dart';
import 'package:nereus_app/features/crm/presentation/indicator_series_charts.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/pipeline_indicators.dart';
import 'package:nereus_app/features/crm/domain/lead_board.dart';
import 'package:nereus_app/features/crm/domain/lead_calendar.dart';
import 'package:nereus_app/features/crm/domain/lead_effort.dart';
import 'package:nereus_app/features/crm/domain/lead_indicators.dart';
import 'package:nereus_app/features/crm/domain/lead_funnel.dart';
import 'package:nereus_app/features/crm/domain/weekly_summary.dart';
import 'package:nereus_app/features/crm/domain/lead_date_range.dart';
import 'package:nereus_app/features/crm/domain/lead_next_step.dart';
import 'package:nereus_app/features/crm/domain/lead_performance.dart';
import 'package:nereus_app/features/crm/domain/lead_requirement.dart';
import 'package:nereus_app/features/crm/domain/quote_file.dart';
import 'package:nereus_app/features/crm/domain/lead_filter.dart';
import 'package:nereus_app/features/crm/domain/report.dart';
import 'package:nereus_app/features/crm/domain/report_pdf.dart';
import 'package:nereus_app/features/crm/domain/report_xlsx.dart';
import 'package:nereus_app/features/crm/presentation/lead_import_dialog.dart';
import 'package:nereus_app/features/crm/presentation/report_export.dart';
import 'package:nereus_app/features/crm/presentation/kanban_column.dart';
import 'package:nereus_app/features/crm/presentation/lead_filter_bar.dart';
import 'package:nereus_app/features/crm/presentation/kpi_widgets.dart';
import 'package:nereus_app/features/crm/presentation/lead_priority_chip.dart';
import 'package:nereus_app/features/crm/domain/lead_priority.dart';
import 'package:nereus_app/features/crm/presentation/lead_form.dart';
import 'package:nereus_app/features/crm/presentation/lead_quick_actions.dart';
import 'package:nereus_app/features/crm/presentation/opportunity_form.dart';
import 'package:nereus_app/features/crm/presentation/pipeline_columns.dart';
import 'package:nereus_app/features/crm/presentation/route_actions.dart';
import 'package:nereus_app/features/crm/presentation/sales_routes_ui.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/google/send_email_dialog.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';
import 'package:nereus_app/features/devices/providers/devices_provider.dart';
import 'package:nereus_app/features/crm/providers/crm_refresh.dart';
import 'package:nereus_app/features/crm/domain/sales_cycle.dart';
import 'package:nereus_app/features/crm/presentation/lead_file_search.dart';
import 'package:nereus_app/features/crm/presentation/lead_file_tile.dart';
import 'package:nereus_app/features/crm/presentation/lead_files_tab.dart';
import 'package:nereus_app/features/crm/presentation/lead_notes_tab.dart';
import 'package:nereus_app/features/crm/presentation/lead_record_action.dart';
import 'package:nereus_app/features/crm/presentation/prospectos_map.dart';
import 'package:nereus_app/features/crm/presentation/requirement_close.dart';
import 'package:nereus_app/features/crm/presentation/sales_cycle_bar.dart';
import 'package:nereus_app/features/crm/providers/lead_records_providers.dart';

part 'prospectos_actions.dart';
part 'prospectos_tour.dart';
part 'prospectos_order.dart';
part 'prospectos_board.dart';
part 'prospectos_card.dart';
part 'prospectos_card_surface.dart';
part 'prospectos_date_range.dart';
part 'prospectos_detail.dart';
part 'prospectos_effort_list.dart';
part 'prospectos_history.dart';
part 'prospectos_marks.dart';
part 'prospectos_directory.dart';
part 'prospectos_performance.dart';
part 'prospectos_requirement_dialog.dart';
part 'prospectos_agenda.dart';
part 'prospectos_calendar.dart';
part 'prospectos_calendar_months.dart';
part 'prospectos_indicators.dart';
part 'prospectos_row_actions.dart';
part 'prospectos_table.dart';
part 'prospectos_views.dart';
part 'prospectos_widgets.dart';

class ProspectosScreen extends ConsumerStatefulWidget {
  const ProspectosScreen({super.key, this.initialLeadId, this.vista});

  /// Vista activa según `?vista=` (kanban, lista, indicadores, calendario,
  /// mapa, agenda).
  final String? vista;

  /// Abre directamente la ficha de este prospecto (desde Mis pendientes).
  final String? initialLeadId;

  @override
  ConsumerState<ProspectosScreen> createState() => _ProspectosScreenState();
}

class _ProspectosScreenState extends ConsumerState<ProspectosScreen> {
  final _searchCtrl = TextEditingController();
  var _query = '';
  late _ProspectosView _view = _ProspectosViewUrl.parse(widget.vista);

  bool get _kanban => _view == _ProspectosView.kanban;

  final _tour = _ProspectosTourKeys();

  Future<void> _startTour(bool canWrite) => showGuidedTour(
    context,
    name: 'Prospectos',
    stops: _prospectosTour(
      keys: _tour,
      canWrite: canWrite,
      show: (view) async {
        if (mounted && _view != view) _goView(view);
      },
    ),
  );

  /// Búsqueda y filtros solo aplican al tablero y a la lista.
  bool get _showsLeadFilters =>
      _view == _ProspectosView.kanban ||
      _view == _ProspectosView.list ||
      _view == _ProspectosView.directory;

  var _filterState = LeadFilter.none;
  var _range = LeadDateRange.all;

  @override
  void initState() {
    super.initState();
    final id = widget.initialLeadId;
    if (id != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openById(id));
    }
  }

  Future<void> _openById(String id) async {
    final canWrite = _canCreateProspect(
      Access(ref.read(sessionProvider).value),
    );
    try {
      final lead = await ref.read(crmRepositoryProvider).lead(id);
      if (!mounted) return;
      await _openDetail(lead, _LeadActions(context, ref, _reload), canWrite);
    } on Object catch (error) {
      if (mounted) showFriendlyError(context, error);
    }
  }

  @override
  void didUpdateWidget(ProspectosScreen old) {
    super.didUpdateWidget(old);
    if (old.vista != widget.vista) {
      _view = _ProspectosViewUrl.parse(widget.vista);
      _filterState = LeadFilter.none;
    }
  }

  void _goView(_ProspectosView view) {
    // La vista vive en la URL: enlace directo y botón atrás.
    setState(() {
      _view = view;
      _filterState = LeadFilter.none;
    });
    final router = GoRouter.maybeOf(context);
    if (router != null &&
        router.routeInformationProvider.value.uri.path == '/prospectos') {
      context.go('/prospectos?vista=${view.slug}');
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _reload() async => refreshCrm(ref);

  Future<void> _import() async {
    final imported = await showLeadImportDialog(context);
    if (imported ?? false) refreshCrm(ref);
  }

  Future<void> _openForm([LeadItem? row]) async {
    // El listado no trae notas, empresa ni planta: editar exige el detalle.
    LeadItem? initial;
    if (row != null) {
      try {
        initial = await ref.read(crmRepositoryProvider).lead(row.id);
      } on Object catch (error) {
        if (mounted) showFriendlyError(context, error);
        return;
      }
      if (!mounted) return;
    }
    final saved = await showEntitySheet<bool>(
      context: context,
      title: initial == null ? 'Nuevo prospecto' : 'Editar prospecto',
      child: LeadForm(initial: initial),
    );
    if ((saved ?? false) && mounted) await _reload();
  }

  Future<void> _openDetail(LeadItem lead, _LeadActions actions, bool canWrite) {
    return showEntitySheet<void>(
      context: context,
      title: lead.name,
      // Ancho para que el ciclo de venta (6 pasos) no se corte.
      maxWidth: 780,
      child: _LeadDetail(lead: lead, actions: actions, canWrite: canWrite),
    );
  }

  @override
  Widget build(BuildContext context) {
    final access = Access(ref.watch(sessionProvider).value);
    final uid = access.session?.user?.id;
    // Orden visual de columnas por usuario. No cambia etapas ni estados.
    final order = _columnOrder(
      ref.watch(uiPreferencesProvider).stringList(prospectosColumnsPrefKey),
    );
    Future<void> saveOrder(List<LeadColumn> next) async {
      if (uid == null) return;
      final saved = await ref
          .read(uiPreferencesProvider.notifier)
          .set(
            prospectosColumnsPrefKey,
            next.map((c) => c.name).toList(),
          );
      if (!context.mounted) return;
      setState(() {});
      if (!saved) showPrefsSaveError(context);
    }

    final canWrite = _canCreateProspect(access);
    final leads = ref.watch(
      leadsProvider((
        from: _range.createdFromParam,
        to: _range.createdToParam,
      )),
    );
    final allLeads = leads.value ?? const <LeadItem>[];
    // El API ya filtra por fecha; el cliente lo repite por si una versión
    // anterior ignora created_from/created_to.
    final inScope = [
      for (final lead in allLeads)
        if (_range.contains(lead.createdAt)) lead,
    ];
    final actions = _LeadActions(context, ref, _reload);
    final needle = _query.trim().toLowerCase();
    bool matchesNeedle(LeadItem lead) =>
        needle.isEmpty ||
        lead.name.toLowerCase().contains(needle) ||
        (lead.company?.toLowerCase().contains(needle) ?? false) ||
        (lead.email?.toLowerCase().contains(needle) ?? false) ||
        (lead.jobTitleName?.toLowerCase().contains(needle) ?? false);
    final items = [
      for (final lead in inScope)
        if (_filterState.matches(lead, kanban: _kanban))
          if (matchesNeedle(lead)) lead,
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          PageHeader(
            kicker: 'Venta / Prospectos / ${_view.label}',
            title: 'Prospectos',
            subtitle: 'Quién es cada contacto y qué se ha hecho con él',
            actions: [
              if (_kanban && uid != null)
                IconButton(
                  tooltip: 'Ordenar columnas',
                  icon: const Icon(Icons.view_column_outlined),
                  onPressed: () async {
                    final next = await _editOrder(context, order);
                    if (next == null || !mounted) return;
                    await saveOrder(next);
                  },
                ),
              IconButton(
                tooltip: 'Recorrido guiado: cómo se usa Prospectos',
                onPressed: () => _startTour(canWrite),
                icon: const Icon(Icons.help_outline_rounded),
              ),
              if (canWrite)
                IconButton(
                  key: _tour.routes,
                  tooltip: 'Mis rutas de prospección',
                  onPressed: () =>
                      showRoutesManager(context, ref, target: 'LEAD'),
                  icon: const Icon(Icons.route_outlined),
                ),
              if (canWrite)
                IconButton(
                  key: _tour.import,
                  tooltip: 'Importar prospectos desde Excel',
                  onPressed: _import,
                  icon: const Icon(Icons.upload_file_rounded),
                ),
              if (canWrite)
                FilledButton.icon(
                  key: _tour.newLead,
                  onPressed: _openForm,
                  icon: const Icon(Icons.add, size: 16),
                  label: Text(context.isCompact ? 'Nuevo' : 'Nuevo prospecto'),
                ),
            ],
          ),
          _ViewTabs(
            key: _tour.tabs,
            filesKey: _tour.files,
            view: _view,
            onChanged: _goView,
            onSearchFiles: () =>
                showLeadFileSearch(context, onOpenLead: _openById),
          ),
          if (allLeads.isNotEmpty || !_range.isAll)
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
                      if (_showsLeadFilters)
                        SizedBox(
                          key: _tour.search,
                          width: context.isCompact ? double.infinity : 340,
                          height: 40,
                          child: TextField(
                            controller: _searchCtrl,
                            onChanged: (v) => setState(() => _query = v),
                            style: const TextStyle(fontSize: 13),
                            decoration: InputDecoration(
                              hintText: context.isCompact
                                  ? 'Buscar...'
                                  : 'Buscar por nombre, empresa o correo...',
                              prefixIcon: const Icon(
                                KildeIcons.search,
                                size: 16,
                              ),
                            ),
                          ),
                        ),
                      if (_showsLeadFilters)
                        KeyedSubtree(
                          key: _tour.filters,
                          child: LeadFilterButton(
                            filter: _filterState,
                            kanban: _kanban,
                            onChanged: (f) => setState(() => _filterState = f),
                          ),
                        ),
                      KeyedSubtree(
                        key: _tour.dates,
                        child: DateRangeButton(
                          range: _range,
                          today: DateTime.now(),
                          onChanged: (range) => setState(() => _range = range),
                        ),
                      ),
                      if (_view == _ProspectosView.indicators ||
                          _view == _ProspectosView.list ||
                          _view == _ProspectosView.directory)
                        ExportButton(
                          key: _tour.export,
                          enabled: _view == _ProspectosView.indicators
                              ? inScope.isNotEmpty
                              : items.isNotEmpty,
                          onExport: (format) {
                            final now = DateTime.now();
                            final label = _range.isAll
                                ? 'Todas las fechas'
                                : _range.label;
                            final report = _view == _ProspectosView.indicators
                                ? indicatorsReport(
                                    LeadIndicators(inScope, now: now),
                                    rangeLabel: label,
                                    now: now,
                                  )
                                : _view == _ProspectosView.list
                                ? leadsReport(
                                    items,
                                    rangeLabel: label,
                                    now: now,
                                  )
                                : agendaReport(
                                    items,
                                    rangeLabel: label,
                                    now: now,
                                  );
                            return saveReport(context, report, format);
                          },
                        ),
                    ],
                  ),
                  if (_showsLeadFilters)
                    LeadActiveFilters(
                      filter: _filterState,
                      kanban: _kanban,
                      onChanged: (f) => setState(() => _filterState = f),
                    ),
                ],
              ),
            ),
          Expanded(
            key: _tour.body,
            child: TideReveal(
              trigger: _view,
              child: _view == _ProspectosView.indicators
                  ? _IndicatorsView(
                      range: _range,
                      leads: inScope,
                      onOpenLead: _openById,
                    )
                  : _view == _ProspectosView.map
                  ? ProspectosMapView(
                      range: (
                        from: _range.createdFromParam,
                        to: _range.createdToParam,
                      ),
                      leads: inScope,
                      onOpenLead: _openById,
                    )
                  : _view == _ProspectosView.calendar
                  ? _CalendarView(onOpenLead: _openById, leads: allLeads)
                  : _view == _ProspectosView.directory
                  // La agenda trae a todos los contactos, no solo prospectos.
                  ? _Directory(
                      matches: (lead) =>
                          _range.contains(lead.createdAt) &&
                          _filterState.matches(lead, kanban: false) &&
                          matchesNeedle(lead),
                      onOpen: (lead) => _openDetail(lead, actions, canWrite),
                      canWrite: canWrite,
                    )
                  : leads.isLoading && allLeads.isEmpty
                  ? AsyncBody(
                      isLoading: true,
                      hasError: false,
                      isEmpty: true,
                      onRetry: _reload,
                      skeleton: switch (_view) {
                        _ProspectosView.kanban => KildeSkeletons.kanban(),
                        _ProspectosView.indicators =>
                          KildeSkeletons.indicators(),
                        _ => KildeSkeletons.rows(),
                      },
                      child: const SizedBox.shrink(),
                    )
                  : leads.hasError && allLeads.isEmpty
                  ? AsyncBody(
                      isLoading: false,
                      hasError: true,
                      isEmpty: true,
                      errorMessage: userFacingErrorMessage(
                        leads.error ?? 'Error',
                      ),
                      isNetworkError: isNetworkFailure(leads.error ?? 'Error'),
                      onRetry: _reload,
                      child: const SizedBox.shrink(),
                    )
                  : !_range.isAll && inScope.isEmpty
                  ? _RangeEmpty(
                      range: _range,
                      onClear: () => setState(() => _range = LeadDateRange.all),
                    )
                  : allLeads.isEmpty || (!_kanban && items.isEmpty)
                  ? _EmptyProspectos(
                      onCreate: canWrite ? _openForm : null,
                    )
                  : _kanban
                  ? _LeadBoard(
                      order: order,
                      onReorder: uid == null ? null : saveOrder,
                      tour: _tour,
                      items: items,
                      canWrite: canWrite,
                      actions: actions,
                      onEdit: _openForm,
                      onOpen: (lead) => _openDetail(lead, actions, canWrite),
                    )
                  : _LeadListView(
                      items: items,
                      canWrite: canWrite,
                      actions: actions,
                      onEdit: _openForm,
                      onOpen: (lead) => _openDetail(lead, actions, canWrite),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

bool _canCreateProspect(Access access) {
  if (!access.isAuthenticated) return false;
  if (access.isSuperuser) return true;
  if (access.session?.branches.isEmpty ?? true) return true;
  return !access.isClient;
}
