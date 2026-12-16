import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/access.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/breakpoints.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/async_body.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/core/widgets/page_header.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/catalog/providers/journey_providers.dart';
import 'package:nereus_app/features/crm/data/crm_repository.dart';
import 'package:nereus_app/features/crm/presentation/calendar_panels.dart';
import 'package:nereus_app/features/crm/presentation/indicator_charts.dart';
import 'package:nereus_app/features/crm/presentation/indicator_group_panel.dart';
import 'package:nereus_app/features/crm/presentation/indicator_series_charts.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_board.dart';
import 'package:nereus_app/features/crm/domain/lead_calendar.dart';
import 'package:nereus_app/features/crm/domain/lead_effort.dart';
import 'package:nereus_app/features/crm/domain/lead_indicators.dart';
import 'package:nereus_app/features/crm/domain/lead_funnel.dart';
import 'package:nereus_app/features/crm/domain/weekly_summary.dart';
import 'package:nereus_app/features/crm/domain/lead_csv.dart';
import 'package:nereus_app/features/crm/domain/lead_date_range.dart';
import 'package:nereus_app/features/crm/domain/lead_next_step.dart';
import 'package:nereus_app/features/crm/domain/lead_performance.dart';
import 'package:nereus_app/features/crm/domain/lead_requirement.dart';
import 'package:nereus_app/features/crm/domain/quote_file.dart';
import 'package:nereus_app/features/crm/presentation/kanban_column.dart';
import 'package:nereus_app/features/crm/presentation/kpi_widgets.dart';
import 'package:nereus_app/features/crm/presentation/lead_priority_chip.dart';
import 'package:nereus_app/features/crm/domain/lead_priority.dart';
import 'package:nereus_app/features/crm/presentation/lead_form.dart';
import 'package:nereus_app/features/crm/presentation/opportunity_form.dart';
import 'package:nereus_app/features/crm/presentation/pipeline_columns.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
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
part 'prospectos_tools.dart';
part 'prospectos_widgets.dart';

class ProspectosScreen extends ConsumerStatefulWidget {
  const ProspectosScreen({super.key, this.initialLeadId});

  /// Abre directamente la ficha de este prospecto (desde Mis pendientes).
  final String? initialLeadId;

  @override
  ConsumerState<ProspectosScreen> createState() => _ProspectosScreenState();
}

class _ProspectosScreenState extends ConsumerState<ProspectosScreen> {
  final _searchCtrl = TextEditingController();
  var _query = '';
  var _view = _ProspectosView.kanban;

  bool get _kanban => _view == _ProspectosView.kanban;

  /// Búsqueda y filtros solo aplican al tablero y a la lista.
  bool get _showsLeadFilters =>
      _view == _ProspectosView.kanban ||
      _view == _ProspectosView.list ||
      _view == _ProspectosView.directory;

  /// Desde Indicadores: filtra la lista por la etapa tocada.
  String? _picked;
  var _range = LeadDateRange.all;

  /// Sin filtro elegido: el tablero muestra todas sus columnas y la lista
  /// solo lo que sigue en gestión.
  String get _filter => _picked ?? (_kanban ? 'ALL' : 'ACTIVE');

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
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _reload() async => refreshCrm(ref);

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
      child: _LeadDetail(lead: lead, actions: actions, canWrite: canWrite),
    );
  }

  bool _matchesFilter(LeadItem lead) {
    return switch (_filter) {
      'ACTIVE' =>
        lead.status != 'CONVERTED' &&
            lead.status != 'ARCHIVED' &&
            lead.status != 'LOST',
      'ALL' => true,
      'NOT_CONTACTED' => lead.notContacted,
      'CONTACTED_ONLY' => !lead.notContacted,
      'WITH_OPPORTUNITY' => lead.hasOpportunity,
      'WITH_REQUIREMENT' => lead.requirementOutcome == 'with_requirement',
      'WITHOUT_REQUIREMENT' => lead.requirementOutcome == 'without_requirement',
      'PRIO_URGENT' ||
      'PRIO_HIGH' ||
      'PRIO_NORMAL' ||
      'PRIO_LOW' => lead.priority == _filter.substring(5),
      _ => lead.status == _filter,
    };
  }

  @override
  Widget build(BuildContext context) {
    final access = Access(ref.watch(sessionProvider).value);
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
    final items = [
      for (final lead in inScope)
        if (_matchesFilter(lead))
          if (needle.isEmpty ||
              lead.name.toLowerCase().contains(needle) ||
              (lead.company?.toLowerCase().contains(needle) ?? false) ||
              (lead.email?.toLowerCase().contains(needle) ?? false) ||
              (lead.jobTitleName?.toLowerCase().contains(needle) ?? false))
            lead,
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          PageHeader(
            title: 'Bitácora de prospectos',
            subtitle: 'Quién es cada contacto y qué se ha hecho con él',
            actions: [
              IconButton(
                tooltip: 'Ayuda: columnas, estados y fechas',
                onPressed: () => _showProspectosHelp(context),
                icon: const Icon(Icons.help_outline_rounded),
              ),
              OutlinedButton.icon(
                onPressed: items.isEmpty
                    ? null
                    : () => _exportLeads(context, items),
                icon: const Icon(Icons.file_download_outlined, size: 16),
                label: const Text('Exportar'),
              ),
              if (canWrite)
                FilledButton.icon(
                  onPressed: _openForm,
                  icon: const Icon(Icons.add, size: 16),
                  label: Text(context.isCompact ? 'Nuevo' : 'Nuevo prospecto'),
                ),
            ],
          ),
          _ViewPills(
            view: _view,
            onChanged: (view) => setState(() => _view = view),
            onSearchFiles: () =>
                showLeadFileSearch(context, onOpenLead: _openById),
          ),
          if (allLeads.isNotEmpty || !_range.isAll)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _DateRangeBar(
                    range: _range,
                    today: DateTime.now(),
                    onChanged: (range) => setState(() => _range = range),
                  ),
                  if (_showsLeadFilters) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 36,
                            child: TextField(
                              controller: _searchCtrl,
                              onChanged: (v) => setState(() => _query = v),
                              style: const TextStyle(fontSize: 13),
                              decoration: InputDecoration(
                                hintText: context.isCompact
                                    ? 'Buscar...'
                                    : 'Buscar por nombre, empresa o correo...',
                                prefixIcon: const Icon(Icons.search, size: 16),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final entry in [
                            ('ACTIVE', 'En gestión'),
                            ('NEW', 'Nuevos'),
                            ('CONTACTED', 'Contactados'),
                            ('QUALIFIED', 'Calificados'),
                            ('NOT_CONTACTED', 'No contactados'),
                            for (final level in LeadPriority.all)
                              ('PRIO_${level.code}', level.label),
                            ('WITH_REQUIREMENT', 'Con requerimiento'),
                            ('WITHOUT_REQUIREMENT', 'Sin requerimiento'),
                            ('CONVERTED', 'Clientes'),
                            ('LOST', 'Perdidos'),
                            ('ALL', 'Todos'),
                          ]) ...[
                            FilterPill(
                              label: entry.$2,
                              selected: _filter == entry.$1,
                              onTap: () => setState(() => _picked = entry.$1),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          Expanded(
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
                : leads.isLoading && allLeads.isEmpty
                ? AsyncBody(
                    isLoading: true,
                    hasError: false,
                    isEmpty: true,
                    onRetry: _reload,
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
                : _view == _ProspectosView.directory
                ? _Directory(
                    leads: items,
                    onOpen: (lead) => _openDetail(lead, actions, canWrite),
                  )
                : _kanban
                ? _LeadBoard(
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
