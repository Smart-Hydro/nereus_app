import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:nereus_app/core/json_util.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/features/crm/data/crm_repository.dart';
import 'package:nereus_app/features/crm/data/fixture_lead_requirements.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/kilde_edit_grant.dart';
import 'package:nereus_app/features/crm/domain/sales_routes.dart';
import 'package:nereus_app/features/crm/domain/contact_channel.dart';
import 'package:nereus_app/features/crm/domain/job_title.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/domain/lead_board.dart';
import 'package:nereus_app/features/crm/domain/lead_links.dart';
import 'package:nereus_app/features/crm/domain/lead_date_range.dart';
import 'package:nereus_app/features/crm/domain/lead_import.dart';
import 'package:nereus_app/features/crm/domain/lead_performance.dart';
import 'package:nereus_app/features/crm/domain/lead_calendar.dart';
import 'package:nereus_app/features/crm/domain/lead_funnel.dart';
import 'package:nereus_app/features/crm/domain/lead_pending.dart';
import 'package:nereus_app/features/crm/domain/weekly_summary.dart';
import 'package:nereus_app/features/crm/domain/lead_requirement.dart';
import 'package:nereus_app/features/crm/domain/nubox_import.dart';
import 'package:nereus_app/features/crm/domain/pipeline_fields.dart';
import 'package:nereus_app/features/crm/domain/quote_share.dart';
import 'package:nereus_app/features/fichas/data/fixture_store.dart';

const _demoContacts = <String, List<String>>{
  'cli-1': ['Rosa Muñoz · presidenta@valle.cl', 'Luis Aravena · operador'],
  'cli-5': ['Roberto Henríquez · rhenriquez@losaromos.cl'],
};

const _demoWells = <String, List<String>>{
  'cli-1': ['Pozo norte · Itata', 'Pozo sur · Itata'],
  'cli-5': ['Los Niches 1', 'Los Niches 2', 'Los Niches 3'],
};

class FixtureCrmRepository extends CrmRepository {
  FixtureCrmRepository({FixtureStore? store})
    : _store = store,
      super(dio: Dio());

  final FixtureStore? _store;

  final List<LeadSourceItem> _sources = [
    const LeadSourceItem(
      id: 'src-1',
      name: 'Referido APR',
      description: 'Comités y cooperativas de agua potable rural',
      color: '#0F766E',
    ),
    const LeadSourceItem(
      id: 'src-2',
      name: 'Licitación / Municipio',
      description: 'Mercado Público y direcciones de obras municipales',
      color: '#193665',
    ),
    const LeadSourceItem(
      id: 'src-3',
      name: 'Terreno / Feria Hidráulica',
      description: 'Contacto directo en terreno o junta de vigilancia',
      color: '#D97706',
    ),
    const LeadSourceItem(
      id: 'src-4',
      name: 'Sitio Web Smart Hydro',
      description: 'Formulario comercial smarthydro.cl',
      color: '#0284C7',
    ),
  ];

  final List<FollowUpCategoryItem> _categories = [
    const FollowUpCategoryItem(
      id: 'cat-1',
      name: 'Visita técnica',
      color: '#0F766E',
      order: 1,
    ),
    const FollowUpCategoryItem(
      id: 'cat-2',
      name: 'Revisión de propuesta',
      color: '#0284C7',
      order: 2,
    ),
    const FollowUpCategoryItem(
      id: 'cat-3',
      name: 'Documentación DGA',
      color: '#D97706',
      order: 3,
    ),
  ];

  final List<OpportunityStageItem> _stages = [
    for (var i = 0; i < defaultWaterStages.length; i++)
      OpportunityStageItem(
        id: 'st-${i + 1}',
        name: defaultWaterStages[i].name,
        isVisible: !hiddenStageNames.contains(defaultWaterStages[i].name),
        order: i,
        probability: defaultWaterStages[i].probability.toDouble(),
        color: defaultWaterStages[i].color,
        isClosed: defaultWaterStages[i].closed,
        isWon: defaultWaterStages[i].won,
      ),
  ];

  final List<LeadItem> _leads = [
    LeadItem(
      id: 'lead-1',
      firstName: 'Roberto',
      lastName: 'Henríquez',
      company: 'Agrícola Los Aromos',
      email: 'rhenriquez@losaromos.cl',
      phone: '+56 9 8412 3301',
      status: 'QUALIFIED',
      score: 85,
      sourceId: 'src-4',
      sourceName: 'Sitio Web Smart Hydro',
      assignedToName: 'Martín Soto',
      notes: 'Tres pozos profundos en Los Niches. Quiere partir en diciembre.',
      requirementOutcome: 'with_requirement',
      requirementText:
          'Telemetría de nivel y caudal en 3 pozos, con alerta de freático.',
      requirementDueDate: DateTime(2026, 12),
      requirementAssignedToName: 'Martín Soto',
      lastContactChannel: 'MEETING',
      createdAt: DateTime(2026, 11, 2, 12),
      priority: 'HIGH',
      lastContactAt: DateTime(2026, 12, 9, 12),
    ),
    LeadItem(
      id: 'lead-2',
      firstName: 'Carmen',
      lastName: 'Sepúlveda',
      company: 'APR San Nicolás Sur',
      email: 'comite@aprsannicolas.cl',
      phone: '+56 9 7654 1190',
      status: 'CONTACTED',
      score: 40,
      sourceId: 'src-1',
      sourceName: 'Referido APR',
      assignedToName: 'Josefa Lagos',
      notes: 'Llamada del 12 de noviembre. El directorio no tiene presupuesto.',
      requirementOutcome: 'without_requirement',
      noRequirementReason:
          'Solo pidió precios. El proyecto queda para el próximo año.',
      lastContactChannel: 'CALL',
      createdAt: DateTime(2026, 12, 10, 12),
      lastContactAt: DateTime(2026, 12, 12, 12),
    ),
    LeadItem(
      id: 'lead-3',
      firstName: 'Andrés',
      lastName: 'Valenzuela',
      company: 'Frutícola Río Cato',
      email: 'avalenzuela@riocato.cl',
      phone: '+56 9 9120 4450',
      status: 'NEW',
      score: 60,
      sourceId: 'src-3',
      sourceName: 'Terreno / Feria Hidráulica',
      assignedToName: 'Martín Soto',
      notes: 'Dejó tarjeta en la feria de Chillán. Nadie lo ha llamado.',
      requirementOutcome: 'not_contacted',
      createdAt: DateTime(2026, 12, 14, 12),
      priority: 'LOW',
    ),
  ];

  final List<OpportunityItem> _opportunities = [
    const OpportunityItem(
      id: 'opp-4',
      title: 'Estación meteorológica y aforo',
      description: 'Sensores de nivel y transmisión en la cuenca del Ñuble.',
      stageId: 'st-1',
      stageName: 'Prospección',
      clientId: 'cli-3',
      clientName: 'Consorcio Riego Ñuble',
      estimatedValue: 11800000,
      weightedValue: 1180000,
      probability: 10,
      expectedCloseDate: '2026-12-20',
      assignedToName: 'Josefa Lagos',
    ),
    const OpportunityItem(
      id: 'opp-5',
      title: 'Cloración y estanque elevado',
      description: 'Automatizar la dosificación y avisar nivel bajo.',
      stageId: 'st-2',
      stageName: 'Captación',
      clientId: 'cli-4',
      clientName: 'APR San Nicolás Sur',
      estimatedValue: 6400000,
      weightedValue: 1280000,
      probability: 20,
      expectedCloseDate: '2026-12-05',
      nextActionAt: '2026-11-24T15:00:00',
      nextActionType: 'CALL',
      assignedToName: 'Josefa Lagos',
    ),
    const OpportunityItem(
      id: 'opp-1',
      title: 'Ampliación 18 puntos de captación',
      description: 'Red de telemetría APR y monitoreo continuo de caudal.',
      stageId: 'st-3',
      stageName: 'Levantamiento',
      clientId: 'cli-1',
      clientName: 'APR Valle del Itata',
      estimatedValue: 28600000,
      weightedValue: 10010000,
      probability: 35,
      expectedCloseDate: '2026-12-15',
      nextActionAt: '2026-11-26T11:00:00',
      nextActionType: 'MEETING',
      assignedToName: 'Josefa Lagos',
    ),
    const OpportunityItem(
      id: 'opp-2',
      title: 'SLA Oro de riego y telemetría',
      description: 'Mantención preventiva, calibración y soporte en 8 horas.',
      stageId: 'st-4',
      stageName: 'Cotización',
      clientId: 'cli-2',
      clientName: 'Viña Lonquén',
      estimatedValue: 9600000,
      weightedValue: 4800000,
      probability: 50,
      expectedCloseDate: '2026-11-30',
      nextActionAt: '2026-11-22T10:00:00',
      nextActionType: 'QUOTE',
      assignedToName: 'Martín Soto',
    ),
    const OpportunityItem(
      id: 'opp-6',
      title: 'Pivote norte y caudal compartido',
      description:
          'El comité comparó con un proveedor local. Falta cerrar alcance.',
      stageId: 'st-5',
      stageName: 'Negociación/Cierre',
      clientId: 'cli-5',
      clientName: 'Agrícola Los Aromos',
      surveyId: 'sv-opp-6',
      quoteCount: 1,
      latestQuoteStatus: 'sent',
      estimatedValue: 22100000,
      weightedValue: 15470000,
      probability: 70,
      expectedCloseDate: '2026-11-28',
      nextActionAt: '2026-11-25T16:30:00',
      nextActionType: 'MEETING',
      assignedToName: 'Martín Soto',
    ),
    const OpportunityItem(
      id: 'opp-3',
      title: 'Segunda etapa pivotes y datalogger',
      description: 'Doce equipos en la caseta de bombeo. OC recibida.',
      stageId: 'st-7',
      stageName: 'Reunión de programación',
      clientId: 'cli-1',
      clientName: 'APR Valle del Itata',
      estimatedValue: 15400000,
      weightedValue: 14630000,
      probability: 95,
      expectedCloseDate: '2026-11-21',
      surveyId: 'sv-opp-3',
      quoteCount: 2,
      latestQuoteStatus: 'accepted',
      nextActionAt: '2026-11-23T09:00:00',
      nextActionType: 'install_planning',
      assignedToName: 'Josefa Lagos',
    ),
    const OpportunityItem(
      id: 'opp-7',
      title: 'Pozos Los Niches, etapa 1',
      description: 'Vendido en octubre. La instalación ya está en Strøm.',
      stageId: 'st-8',
      stageName: 'Ganada',
      clientId: 'cli-5',
      clientName: 'Agrícola Los Aromos',
      estimatedValue: 8900000,
      actualValue: 8900000,
      weightedValue: 8900000,
      probability: 100,
      expectedCloseDate: '2026-10-18',
      surveyId: 'sv-opp-7',
      quoteCount: 1,
      latestQuoteStatus: 'draft',
      assignedToName: 'Martín Soto',
    ),
    const OpportunityItem(
      id: 'opp-8',
      title: 'Aforo satelital Río Cato',
      description: 'El directorio eligió otra oferta por precio.',
      stageId: 'st-9',
      stageName: 'Perdida',
      clientId: 'cli-6',
      clientName: 'Frutícola Río Cato',
      estimatedValue: 7300000,
      weightedValue: 0,
      probability: 0,
      expectedCloseDate: '2026-10-30',
      lostReasonId: 'lr-1',
      lostReasonName: 'Precio',
      lostReasonText: 'Quedaron 18% sobre la oferta local.',
      assignedToName: 'Josefa Lagos',
    ),
  ];

  final Map<String, List<FollowUpItem>> _activities = {
    'opp-1': [
      FollowUpItem(
        id: 'act-hoy',
        description: 'Llamar al APR Valle del Itata',
        activityType: 'CALL',
        status: 'doing',
        priority: 'high',
        points: 2,
        scheduledAt: DateTime.now(),
        createdByName: 'Josefa Lagos',
        opportunityId: 'opp-1',
      ),
      FollowUpItem(
        id: 'act-1',
        description: 'Presentación de propuesta en junta de vecinos APR',
        activityType: 'MEETING',
        points: 5,
        categoryId: 'cat-2',
        categoryName: 'Revisión de propuesta',
        scheduledAt: DateTime(2026, 10, 25, 11),
        createdByName: 'Josefa Lagos',
        opportunityId: 'opp-1',
      ),
      FollowUpItem(
        id: 'act-2',
        description: 'Levantamiento hidráulico de los 18 puntos completado',
        activityType: 'TASK',
        categoryId: 'cat-1',
        categoryName: 'Visita técnica',
        isCompleted: true,
        status: 'done',
        completionNote: 'Se midieron los 18 puntos y se dejó el informe.',
        scheduledAt: DateTime(2026, 10, 18, 9, 30),
        createdByName: 'Héctor Muñoz',
        opportunityId: 'opp-1',
      ),
    ],
    'opp-7': [
      FollowUpItem(
        id: 'hito-1',
        description: 'Instalación en Los Niches',
        activityType: 'strom_install',
        scheduledAt: DateTime(2026, 10, 28, 9),
        isCompleted: true,
        createdByName: 'Héctor Muñoz',
        assignedToName: 'Héctor Muñoz',
        opportunityId: 'opp-7',
      ),
      FollowUpItem(
        id: 'hito-2',
        description: 'Puesta en marcha y datos en plataforma',
        activityType: 'strom_commissioning',
        scheduledAt: DateTime(2026, 11, 3, 11),
        isCompleted: true,
        createdByName: 'Héctor Muñoz',
        assignedToName: 'Héctor Muñoz',
        opportunityId: 'opp-7',
      ),
      FollowUpItem(
        id: 'hito-3',
        description: 'Entrega del proyecto',
        activityType: 'strom_handover',
        scheduledAt: DateTime(2026, 11, 10, 16),
        isCompleted: true,
        createdByName: 'Josefa Lagos',
        assignedToName: 'Josefa Lagos',
        opportunityId: 'opp-7',
      ),
      FollowUpItem(
        id: 'hito-4',
        description: 'Capacitación Ikolu',
        activityType: 'strom_ikolu_training',
        scheduledAt: DateTime(2026, 11, 18, 10),
        isCompleted: true,
        createdByName: 'Martín Soto',
        assignedToName: 'Martín Soto',
        opportunityId: 'opp-7',
      ),
    ],
  };

  final Map<String, List<ProposalItem>> _proposals = {
    'opp-1': [
      const ProposalItem(
        id: 'prop-1',
        productName: 'Datalogger SmartHydro N1 + Telemetría',
        quantity: 18,
        unitPrice: 1250000,
        totalPrice: 22500000,
        notes: 'Incluye gabinete IP67 y panel solar',
      ),
      const ProposalItem(
        id: 'prop-2',
        serviceName: 'Puesta en marcha y habilitación DGA MEE',
        quantity: 1,
        unitPrice: 6100000,
        totalPrice: 6100000,
        notes: 'Certificación y pruebas de transmisión',
      ),
    ],
  };

  int _seq = 100;

  @override
  Future<CrmDashboardSummary> summary({String? start, String? end}) async {
    var openCount = 0;
    var wonCount = 0;
    var openVal = 0.0;
    var weightedVal = 0.0;
    var wonVal = 0.0;
    for (final opp in _opportunities) {
      final st = _stages.where((s) => s.id == opp.stageId).firstOrNull;
      if (st != null && st.isWon) {
        wonCount++;
        wonVal += opp.actualValue > 0 ? opp.actualValue : opp.estimatedValue;
      } else if (st == null || !st.isClosed) {
        openCount++;
        openVal += opp.estimatedValue;
        weightedVal += opp.estimatedValue * ((st?.probability ?? 20) / 100.0);
      }
    }
    return CrmDashboardSummary(
      newLeads: _leads.where((l) => l.status != 'CONVERTED').length,
      convertedLeads: _leads.where((l) => l.status == 'CONVERTED').length,
      openOpportunities: openCount,
      openValue: openVal,
      openWeightedValue: weightedVal,
      wonCount: wonCount,
      wonValue: wonVal,
      completedActivities: 4,
      overdueActivities: 1,
      todayActivities: 2,
      totalCustomers: 12,
    );
  }

  @override
  Future<List<LeadSourceItem>> leadSources() async =>
      List.unmodifiable(_sources);

  @override
  Future<LeadSourceItem> createLeadSource({
    required String name,
    String? description,
    String? color,
  }) async {
    final clean = name.trim();
    if (_sources.any((s) => s.name.toLowerCase() == clean.toLowerCase())) {
      throw const ApiError(
        message: 'Ya existe un registro con este nombre en esta sucursal.',
      );
    }
    final item = LeadSourceItem(
      id: 'src-${_sources.length + 1}',
      name: clean,
      description: description,
      color: color ?? '#1890ff',
    );
    _sources.add(item);
    return item;
  }

  @override
  Future<LeadSourceItem> updateLeadSource({
    required String id,
    String? name,
    String? color,
    bool? isActive,
  }) async {
    final index = _sources.indexWhere((s) => s.id == id);
    if (index < 0) throw const ApiError(message: 'No encontramos esta fuente.');
    final current = _sources[index];
    final clean = name?.trim();
    if (clean != null &&
        _sources.any(
          (s) => s.id != id && s.name.toLowerCase() == clean.toLowerCase(),
        )) {
      throw const ApiError(
        message: 'Ya existe un registro con este nombre en esta sucursal.',
      );
    }
    final updated = LeadSourceItem(
      id: current.id,
      name: clean ?? current.name,
      description: current.description,
      color: color ?? current.color,
      isActive: isActive ?? current.isActive,
    );
    _sources[index] = updated;
    return updated;
  }

  @override
  Future<List<FollowUpCategoryItem>> followUpCategories() async =>
      List.unmodifiable(_categories);

  /// `has_opportunity` lo calcula el API: una oportunidad perdida no cuenta.
  LeadItem _withDeals(LeadItem lead) =>
      _opportunities.any((o) => o.leadId == lead.id && !_isLostDeal(o))
      ? lead.withOpportunity()
      : lead;

  bool _isLostDeal(OpportunityItem deal) =>
      deal.isLost || _stages.any((s) => s.id == deal.stageId && s.isLost);

  @override
  Future<List<LeadItem>> leads({
    String? status,
    String? search,
    String? sourceId,
    String? createdFrom,
    String? createdTo,
    bool agenda = false,
  }) async {
    final range = LeadDateRange(
      from: DateTime.tryParse(createdFrom ?? ''),
      to: DateTime.tryParse(createdTo ?? ''),
    );
    return _leads.map(_withDeals).where((lead) {
      if (!range.contains(lead.createdAt)) return false;
      // Como el API: solo la agenda ve a los que no son prospectos.
      if (!agenda && lead.links.relationType != defaultRelation) return false;
      if (status != null && status.isNotEmpty && lead.status != status) {
        return false;
      }
      if (sourceId != null &&
          sourceId.isNotEmpty &&
          lead.sourceId != sourceId) {
        return false;
      }
      if (search != null && search.trim().isNotEmpty) {
        final q = search.toLowerCase();
        final hay = '${lead.name} ${lead.company ?? ''} ${lead.email ?? ''}'
            .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  @override
  Future<LeadItem> lead(String id) async =>
      _withDeals(_leads.firstWhere((l) => l.id == id));

  /// Embudo demo sobre los prospectos del fixture (acumulado, como el API).
  @override
  Future<LeadFunnel> leadFunnel({
    String? createdFrom,
    String? createdTo,
  }) async {
    final leads = await this.leads(
      createdFrom: createdFrom,
      createdTo: createdTo,
    );
    return LeadFunnel(
      prospects: leads.length,
      contacted: leads.where((l) => !l.notContacted).length,
      withRequirement: leads
          .where((l) => l.requirementOutcome == 'with_requirement')
          .length,
      withOpportunity: leads.where((l) => l.hasOpportunity).length,
      withSurvey: leads.where((l) => l.hasSurvey).length,
      quoted: 0,
      won: leads.where((l) => l.status == 'CONVERTED').length,
      lost: leads
          .where((l) => l.status == 'LOST' || l.status == 'ARCHIVED')
          .length,
    );
  }

  /// Calendario demo: vencimientos de requerimiento dentro del rango.
  @override
  Future<List<LeadCalendarEvent>> calendarEvents({
    required String from,
    required String to,
    String? leadId,
  }) async {
    final start = DateTime.tryParse(from);
    final end = DateTime.tryParse(to);
    final now = DateTime.now();
    return [
      for (final lead in _leads)
        if (lead.requirementDueDate case final due?
            when leadId == null || leadId == lead.id)
          if (start == null ||
              end == null ||
              (!due.isBefore(start) && !due.isAfter(end)))
            LeadCalendarEvent(
              id: 'req-${lead.id}',
              type: 'requirement',
              title: lead.requirementText ?? 'Acción',
              date: due,
              leadId: lead.id,
              leadName: lead.name,
              assignedToName: lead.requirementAssignedToName,
              priority: lead.priority,
              isOverdue: due.isBefore(now),
            ),
    ];
  }

  /// Pendientes demo: prospectos con requerimiento abierto.
  @override
  Future<List<LeadPendingItem>> myPending() async {
    final now = DateTime.now();
    return [
      for (final lead in _leads)
        if (lead.requirementOutcome == 'with_requirement' && !lead.isClosed)
          LeadPendingItem(
            id: lead.id,
            name: lead.name,
            company: lead.company,
            priority: lead.priority,
            requirementText: lead.requirementText,
            requirementDueDate: lead.requirementDueDate,
            isOverdue:
                lead.requirementDueDate != null &&
                lead.requirementDueDate!.isBefore(now),
            requirementAssignedToName: lead.requirementAssignedToName,
            lastContactAt: lead.lastContactAt,
          ),
    ];
  }

  /// Resumen demo calculado sobre los prospectos del fixture.
  @override
  Future<WeeklySummary> weeklySummary({int days = 7}) async {
    final now = DateTime.now();
    final since = now.subtract(Duration(days: days));
    final total = _leads.length;
    final pending = await myPending();
    final contacted = _leads.where((l) => l.lastContactAt != null).length;
    final converted = _leads.where((l) => l.status == 'CONVERTED').length;
    final lost = _leads
        .where((l) => l.status == 'LOST' || l.status == 'ARCHIVED')
        .length;
    return WeeklySummary(
      days: days,
      contacts: _requirements.values.fold<int>(
        0,
        (n, h) => n + h.length,
      ),
      newLeads: _leads
          .where((l) => l.createdAt != null && l.createdAt!.isAfter(since))
          .length,
      openRequirements: pending.length,
      overdue: pending.where((p) => p.isOverdue).length,
      converted: converted,
      lost: lost,
      contactedWithin48hPct: total == 0 ? null : contacted * 100 / total,
      avgDaysToFirstContact: null,
      conversionRatePct: total == 0 ? null : converted * 100 / total,
    );
  }

  /// Cifras demo coherentes con el historial y las oportunidades del lead.
  @override
  Future<LeadPerformance> leadPerformance(String id) async {
    final lead = _leads.firstWhere((l) => l.id == id);
    final history = _requirements[id] ?? const <LeadRequirementItem>[];
    final deals = _opportunities.where((o) => o.leadId == id).toList();
    final now = DateTime.now();
    final converted = lead.status == 'CONVERTED';
    return LeadPerformance(
      daysOpen: lead.createdAt == null
          ? null
          : now.difference(lead.createdAt!).inDays,
      daysToFirstContact: lead.createdAt == null || history.isEmpty
          ? null
          : _firstContact(history)?.difference(lead.createdAt!).inDays,
      contactsCount: history.length,
      requirementsWithCount: history
          .where((h) => h.outcome == 'with_requirement')
          .length,
      activitiesCount: history.length + deals.length,
      opportunitiesCount: deals.length,
      stage: deals.isEmpty ? null : deals.first.stageName,
      converted: converted,
      daysToConversion: converted ? 0 : null,
      lastContactAt: lead.lastContactAt,
    );
  }

  DateTime? _firstContact(List<LeadRequirementItem> history) {
    final dates = [
      for (final h in history)
        if (h.created != null) h.created!,
    ];
    if (dates.isEmpty) return null;
    dates.sort();
    return dates.first;
  }

  /// Cierre o reapertura de un requerimiento en la demo.
  void replaceRequirement(
    String leadId,
    String requirementId,
    LeadRequirementItem Function(LeadRequirementItem item) change,
  ) {
    final current = _requirements[leadId] ?? const <LeadRequirementItem>[];
    _requirements[leadId] = [
      for (final item in current)
        if (item.id == requirementId) change(item) else item,
    ];
  }

  final _requirements = fixtureLeadRequirements();

  @override
  Future<LeadRequirementPage> leadRequirements(
    String id, {
    int page = 1,
  }) async => (
    items: List<LeadRequirementItem>.of(_requirements[id] ?? const []),
    hasMore: false,
  );

  final _jobTitles = <JobTitleItem>[
    const JobTitleItem(id: '1', name: 'Gerente General'),
    const JobTitleItem(id: '2', name: 'Administrador'),
  ];

  @override
  Future<List<JobTitleItem>> jobTitles() async => List.of(_jobTitles);

  @override
  Future<JobTitleItem> createJobTitle(String name) async {
    final item = JobTitleItem(id: '${_jobTitles.length + 1}', name: name);
    _jobTitles.add(item);
    return item;
  }

  final _channels = <ContactChannelItem>[];

  @override
  Future<List<ContactChannelItem>> contactChannels() async =>
      List.of(_channels);

  @override
  Future<ContactChannelItem> createContactChannel(String name) async {
    final item = ContactChannelItem(
      id: 'cc-${_channels.length + 1}',
      code: 'ch_${_channels.length + 1}',
      name: name,
    );
    _channels.add(item);
    return item;
  }

  @override
  Future<void> renameContactChannel(String id, String name) async {
    final i = _channels.indexWhere((c) => c.id == id);
    if (i >= 0) {
      _channels[i] = ContactChannelItem(
        id: id,
        code: _channels[i].code,
        name: name,
      );
    }
  }

  @override
  Future<void> deleteContactChannel(String id) async =>
      _channels.removeWhere((c) => c.id == id);

  String? _jobTitleName(String? id) =>
      _jobTitles.where((t) => t.id == id).firstOrNull?.name;

  @override
  Future<List<int>> leadImportTemplate() async => const [80, 75, 3, 4];

  @override
  Future<LeadImportReport> importLeads({
    required String name,
    required List<int> bytes,
    required bool dryRun,
  }) async => LeadImportReport(
    dryRun: dryRun,
    total: 0,
    valid: 0,
    duplicates: 0,
    errors: 0,
    rows: const [],
  );

  @override
  Future<LeadItem> createLead({
    String? jobTitleId,
    required String firstName,
    String? lastName,
    String? email,
    String? phone,
    String? company,
    String? notes,
    String? sourceId,
    int score = 0,
    LeadLinks? links,
    String? region,
    String? commune,
  }) async {
    final src = _sources.where((s) => s.id == sourceId).firstOrNull;
    final item = LeadItem(
      jobTitleId: jobTitleId,
      jobTitleName: _jobTitleName(jobTitleId),
      id: 'lead-${++_seq}',
      createdAt: DateTime.now(),
      firstName: firstName,
      lastName: lastName,
      email: email,
      phone: phone,
      company: company,
      notes: notes,
      sourceId: sourceId,
      sourceName: src?.name,
      score: score,
      links: links ?? const LeadLinks(),
      region: region ?? '',
      commune: commune ?? '',
      regionEffective: (region ?? '').isEmpty ? null : region,
    );
    _leads.insert(0, item);
    return item;
  }

  @override
  Future<LeadItem> updateLead({
    String? jobTitleId,
    required String id,
    required String firstName,
    String? lastName,
    String? email,
    String? phone,
    String? company,
    String? notes,
    String? sourceId,
    String? status,
    int? score,
    LeadLinks? links,
    String? priority,
    String? region,
    String? commune,
  }) async {
    final idx = _leads.indexWhere((l) => l.id == id);
    if (idx < 0) return _leads.first;
    final prev = _leads[idx];
    final nextSrcId = sourceId ?? prev.sourceId;
    final src = _sources.where((s) => s.id == nextSrcId).firstOrNull;
    final updated = LeadItem(
      jobTitleId: jobTitleId ?? prev.jobTitleId,
      jobTitleName: _jobTitleName(jobTitleId ?? prev.jobTitleId),
      id: prev.id,
      createdAt: prev.createdAt,
      lastContactAt: prev.lastContactAt,
      firstName: firstName,
      lastName: lastName ?? prev.lastName,
      email: email ?? prev.email,
      phone: phone ?? prev.phone,
      company: company ?? prev.company,
      notes: notes ?? prev.notes,
      status: status ?? prev.status,
      score: score ?? prev.score,
      sourceId: nextSrcId,
      sourceName: src?.name ?? prev.sourceName,
      convertedClientId: prev.convertedClientId,
      requirementOutcome: prev.requirementOutcome,
      requirementText: prev.requirementText,
      noRequirementReason: prev.noRequirementReason,
      requirementDueDate: prev.requirementDueDate,
      requirementAssignedToId: prev.requirementAssignedToId,
      requirementAssignedToName: prev.requirementAssignedToName,
      lastContactChannel: prev.lastContactChannel,
      links: links ?? prev.links,
      priority: priority ?? prev.priority,
      region: region ?? prev.region,
      commune: commune ?? prev.commune,
      regionEffective: region == null
          ? prev.regionEffective
          : (region.isEmpty ? null : region),
    );
    _leads[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteLead(String id) async =>
      _leads.removeWhere((l) => l.id == id);

  @override
  Future<void> setLeadStatus({
    required String id,
    required String status,
    String? noRequirementReason,
  }) async {
    final prev = _leads.where((l) => l.id == id).firstOrNull;
    if (prev != null) {
      await updateLead(id: id, firstName: prev.firstName, status: status);
    }
  }

  @override
  Future<LeadItem> convertLead(String id) async {
    final idx = _leads.indexWhere((l) => l.id == id);
    if (idx < 0) return _leads.first;
    final prev = _leads[idx];
    final converted = LeadItem(
      id: prev.id,
      createdAt: prev.createdAt,
      lastContactAt: prev.lastContactAt,
      firstName: prev.firstName,
      lastName: prev.lastName,
      email: prev.email,
      phone: prev.phone,
      company: prev.company,
      notes: prev.notes,
      status: 'CONVERTED',
      score: prev.score,
      sourceId: prev.sourceId,
      sourceName: prev.sourceName,
      convertedClientId: 'cli-1',
      links: prev.links,
    );
    _leads[idx] = converted;
    return converted;
  }

  @override
  Future<List<OpportunityStageItem>> stages() async =>
      List.unmodifiable(presentStages(_stages));

  @override
  Future<void> seedWaterStages() async {}

  @override
  Future<List<OpportunityItem>> opportunities({
    String? clientId,
    String? stageId,
    String? search,
  }) async {
    return _opportunities.where((opp) {
      if (clientId != null && clientId.isNotEmpty && opp.clientId != clientId) {
        return false;
      }
      if (stageId != null && stageId.isNotEmpty && opp.stageId != stageId) {
        return false;
      }
      if (search != null && search.trim().isNotEmpty) {
        final q = search.toLowerCase();
        if (!'${opp.title} ${opp.clientName ?? ''}'.toLowerCase().contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  @override
  Future<OpportunityItem> retrieve(String id) async => _opportunities
      .firstWhere((o) => o.id == id, orElse: () => _opportunities.first);

  @override
  Future<OpportunityItem> createOpportunity({
    required String title,
    required String stageId,
    String? description,
    String? notes,
    String? clientId,
    String? leadId,
    double estimatedValue = 0,
    double actualValue = 0,
    String? expectedCloseDate,
    OpportunityExtras? extras,
  }) async {
    final stage = _stages.where((s) => s.id == stageId).firstOrNull;
    final item = OpportunityItem(
      id: 'opp-${++_seq}',
      title: title,
      description: description ?? notes,
      stageId: stageId,
      stageName: stage?.name,
      clientId: clientId,
      clientName: clientId != null ? 'Cliente asociado' : null,
      estimatedValue: estimatedValue,
      actualValue: actualValue,
      weightedValue: estimatedValue * ((stage?.probability ?? 20) / 100.0),
      expectedCloseDate: expectedCloseDate,
      leadId: leadId,
      pointsCount: extras?.points ?? 0,
      region: extras?.region ?? '',
      commune: extras?.commune ?? '',
      sectorId: extras?.sectorId,
      requiresSurvey: extras?.requiresSurvey ?? true,
    );
    _opportunities.insert(0, item);
    return item;
  }

  @override
  Future<OpportunityItem> updateOpportunity({
    required String id,
    required String title,
    String? stageId,
    String? description,
    String? notes,
    String? clientId,
    double? estimatedValue,
    double? actualValue,
    String? expectedCloseDate,
    OpportunityExtras? extras,
  }) async {
    final idx = _opportunities.indexWhere((o) => o.id == id);
    if (idx < 0) return _opportunities.first;
    final prev = _opportunities[idx];
    final nextStageId = stageId ?? prev.stageId;
    final stage = _stages.where((s) => s.id == nextStageId).firstOrNull;
    final nextVal = estimatedValue ?? prev.estimatedValue;
    final updated = _touch(
      prev,
      title: title,
      description: description ?? notes ?? prev.description,
      stageId: nextStageId,
      stageName: stage?.name ?? prev.stageName,
      clientId: clientId ?? prev.clientId,
      estimatedValue: nextVal,
      actualValue: actualValue ?? prev.actualValue,
      weightedValue: nextVal * ((stage?.probability ?? prev.probability) / 100),
      probability: stage?.probability ?? prev.probability,
      expectedCloseDate: expectedCloseDate ?? prev.expectedCloseDate,
      extras: extras,
    );
    _opportunities[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteOpportunity(String id) async =>
      _opportunities.removeWhere((o) => o.id == id);

  @override
  Future<void> move({
    required String id,
    required String stageId,
    String? lostReasonId,
    String? lostReasonText,
    String? overrideReason,
  }) async {
    final index = _opportunities.indexWhere((item) => item.id == id);
    if (index < 0) return;
    final opp = _opportunities[index];
    final stage = _stages.where((item) => item.id == stageId).firstOrNull;
    if (stage != null &&
        stage.isLost &&
        (lostReasonId == null || lostReasonId.isEmpty)) {
      throw StateError('Marcar Perdida exige un motivo.');
    }
    final reason = _lost.where((item) => item.id == lostReasonId).firstOrNull;
    _opportunities[index] = _touch(
      opp,
      stageId: stageId,
      stageName: stage?.name ?? opp.stageName,
      probability: stage?.probability ?? opp.probability,
      weightedValue: opp.estimatedValue * ((stage?.probability ?? 0) / 100),
      actualValue: (stage?.isWon ?? false)
          ? opp.estimatedValue
          : opp.actualValue,
      lostReasonId: lostReasonId ?? opp.lostReasonId,
      lostReasonName: reason?.name ?? opp.lostReasonName,
      lostReasonText: lostReasonText ?? opp.lostReasonText,
    );
    _activities
        .putIfAbsent(id, () => [])
        .insert(
          0,
          FollowUpItem(
            id: 'act-${++_seq}',
            description: lostReasonText ?? 'Cambio de etapa',
            activityType: 'STAGE_CHANGE',
            createdByName: 'Demo',
          ),
        );
  }

  @override
  Future<List<FollowUpItem>> todayActivities() async {
    final today = DateTime.now();
    return [
      for (final list in _activities.values)
        for (final item in list)
          if (!item.isCompleted &&
              item.scheduledAt != null &&
              item.scheduledAt!.year == today.year &&
              item.scheduledAt!.month == today.month &&
              item.scheduledAt!.day == today.day)
            item,
    ];
  }

  @override
  Future<List<FollowUpItem>> activities(String opportunityId) async =>
      List.unmodifiable(_activities[opportunityId] ?? const []);

  @override
  Future<void> createActivity({
    required String opportunityId,
    required String activityType,
    required String description,
    String? categoryId,
    DateTime? scheduledAt,
    DateTime? endAt,
    String? intakeOn,
    bool? siteVisitNeeded,
    String? installRequirements,
    String? assignedToId,
    String priority = 'normal',
    String status = 'todo',
  }) async {
    final cat = _categories.where((c) => c.id == categoryId).firstOrNull;
    _activities
        .putIfAbsent(opportunityId, () => [])
        .insert(
          0,
          FollowUpItem(
            id: 'act-${++_seq}',
            description: description,
            activityType: activityType,
            categoryId: categoryId,
            categoryName: cat?.name,
            scheduledAt: scheduledAt,
            endAt: endAt,
            createdByName: 'Demostración',
            opportunityId: opportunityId,
            status: status,
            priority: priority,
            typeLabel: _taskTypes
                .where((t) => t.key == activityType)
                .firstOrNull
                ?.label,
            points:
                _taskTypes
                    .where((t) => t.key == activityType)
                    .firstOrNull
                    ?.points ??
                0,
          ),
        );
  }

  final List<TaskTypeItem> _taskTypes = [
    for (final e in activityTypeLabels.entries)
      if (e.key != 'STAGE_CHANGE')
        TaskTypeItem(
          key: e.key,
          label: e.value,
          points: switch (e.key) {
            'VISIT' => 10,
            'MEETING' => 5,
            'CALL' => 2,
            _ => 0,
          },
        ),
  ];
  final Map<String, List<TaskFileItem>> _taskFiles = {};

  void _patchActivity(String id, FollowUpItem Function(FollowUpItem) f) {
    for (final list in _activities.values) {
      final idx = list.indexWhere((a) => a.id == id);
      if (idx >= 0) list[idx] = f(list[idx]);
    }
  }

  @override
  Future<void> updateActivity(String id, Map<String, Object?> patch) async {
    final next = patch['status'] as String?;
    final note = patch['completion_note'] as String?;
    _patchActivity(
      id,
      (a) => a.copyWith(
        status: next,
        isCompleted: next == null ? null : next == 'done',
        completedAt: next == 'done' ? DateTime.now() : null,
        completionNote: note,
      ),
    );
  }

  @override
  Future<List<TaskFileItem>> activityFiles(String id) async =>
      List.unmodifiable(_taskFiles[id] ?? const []);

  @override
  Future<void> uploadActivityFile(
    String id, {
    required String name,
    required List<int> bytes,
  }) async {
    final files = _taskFiles.putIfAbsent(id, () => []);
    files.add(
      TaskFileItem(
        id: 'tf-${++_seq}',
        name: name,
        sizeBytes: bytes.length,
      ),
    );
    _patchActivity(id, (a) => a.copyWith(filesCount: files.length));
  }

  @override
  Future<List<int>> downloadActivityFile(String id, String fileId) async =>
      const [];

  @override
  Future<void> deleteActivityFile(String id, String fileId) async {
    final files = _taskFiles[id] ?? [];
    files.removeWhere((f) => f.id == fileId);
    _patchActivity(id, (a) => a.copyWith(filesCount: files.length));
  }

  @override
  Future<List<TaskTypeItem>> taskTypes() async => List.unmodifiable(_taskTypes);

  @override
  Future<void> saveTaskType({
    String? rowId,
    String? key,
    String? label,
    double value = 0,
    int points = 0,
  }) async {
    final idx = _taskTypes.indexWhere((t) => t.key == (rowId ?? key));
    if (idx >= 0) {
      final prev = _taskTypes[idx];
      _taskTypes[idx] = TaskTypeItem(
        key: prev.key,
        label: label ?? prev.label,
        custom: prev.custom,
        rowId: prev.key,
        value: value,
        points: points,
      );
    } else if (label != null) {
      final slug = 'x_${label.toLowerCase().replaceAll(RegExp(r'\W+'), '_')}';
      _taskTypes.add(
        TaskTypeItem(
          key: slug,
          label: label,
          custom: true,
          rowId: slug,
          value: value,
          points: points,
        ),
      );
    }
  }

  @override
  Future<void> deleteTaskType(String rowId) async =>
      _taskTypes.removeWhere((t) => t.key == rowId && t.custom);

  @override
  Future<void> deleteActivity(String id) async {
    for (final list in _activities.values) {
      list.removeWhere((a) => a.id == id);
    }
  }

  @override
  Future<void> completeActivity(String id, {String? note}) async {
    _patchActivity(
      id,
      (a) => a.copyWith(
        status: 'done',
        isCompleted: true,
        completedAt: DateTime.now(),
        completionNote: note,
      ),
    );
  }

  @override
  Future<List<ProposalItem>> proposals(String opportunityId) async =>
      List.unmodifiable(_proposals[opportunityId] ?? const []);

  @override
  Future<void> createProposal({
    required String opportunityId,
    String? productId,
    String? serviceId,
    double quantity = 1,
    double unitPrice = 0,
    double discount = 0,
    String? notes,
  }) async {
    _proposals
        .putIfAbsent(opportunityId, () => [])
        .add(
          ProposalItem(
            id: 'prop-${++_seq}',
            productId: productId,
            productName: notes != null && notes.isNotEmpty
                ? notes
                : 'Ítem comercial',
            quantity: quantity,
            unitPrice: unitPrice,
            discount: discount,
            totalPrice: quantity * unitPrice * (1 - discount / 100),
            notes: notes,
          ),
        );
  }

  @override
  Future<void> deleteProposal(String id) async {
    for (final list in _proposals.values) {
      list.removeWhere((p) => p.id == id);
    }
  }

  @override
  Future<LeadItem> registerContact({
    required String leadId,
    required String channel,
    required String outcome,
    String? requirementText,
    String? reason,
    DateTime? requirementDueDate,
    String? requirementAssignedToId,
    String? priority,
  }) async {
    final index = _leads.indexWhere((lead) => lead.id == leadId);
    if (index < 0) {
      return LeadItem(id: leadId, firstName: 'Prospecto');
    }
    final current = _leads[index];
    final withRequirement = outcome == 'with_requirement';
    final next = LeadItem(
      id: current.id,
      createdAt: current.createdAt,
      lastContactAt: current.lastContactAt,
      firstName: current.firstName,
      lastName: current.lastName,
      email: current.email,
      phone: current.phone,
      company: current.company,
      status: 'CONTACTED',
      score: current.score,
      sourceId: current.sourceId,
      sourceName: current.sourceName,
      notes: current.notes,
      requirementOutcome: outcome,
      requirementText: requirementText,
      noRequirementReason: reason,
      requirementDueDate: withRequirement ? requirementDueDate : null,
      requirementAssignedToId: withRequirement ? requirementAssignedToId : null,
      // El fixture usa el nombre como userId del equipo.
      requirementAssignedToName: withRequirement
          ? requirementAssignedToId
          : null,
      lastContactChannel: channel,
      lastContactChannelName:
          contactChannelLabels[channel] ??
          _channels.where((c) => c.code == channel).firstOrNull?.name,
      priority: priority ?? current.priority,
      links: current.links,
    );
    _leads[index] = next;
    final history = _requirements.putIfAbsent(leadId, () => []);
    history.insert(
      0,
      LeadRequirementItem(
        id: 'req-${++_seq}',
        outcome: outcome,
        outcomeDisplay: withRequirement ? 'Con acción' : 'Sin acción',
        channel: channel,
        channelDisplay:
            contactChannelLabels[channel] ??
            _channels.where((c) => c.code == channel).firstOrNull?.name ??
            channel,
        text: requirementText ?? '',
        reason: reason ?? '',
        dueDate: next.requirementDueDate,
        assignedToName: next.requirementAssignedToName ?? '',
        created: DateTime.now(),
      ),
    );
    return next;
  }

  final List<KildeQuote> _quotes = [
    const KildeQuote(
      id: 'q-1042',
      number: 'COT-1042 · APR Valle del Itata',
      status: 'draft',
      discountStatus: 'approved',
      total: 28600000,
      version: 2,
      validUntil: '2035-12-31',
      opportunityId: 'opp-1',
      clientName: 'APR Valle del Itata',
      observation: 'Telemetría de pozo y puesta en marcha.',
      lines: [
        QuoteLine(
          name: 'Datalogger de pozo',
          quantity: 2,
          unitPrice: 9800000,
        ),
        QuoteLine(name: 'Puesta en marcha', quantity: 1, unitPrice: 9000000),
      ],
    ),
    const KildeQuote(
      id: 'q-1051',
      number: 'COT-1051 · Viña Lonquén',
      status: 'draft',
      discountStatus: 'pending',
      total: 9600000,
      version: 1,
      validUntil: '2027-06-30',
      opportunityId: 'opp-2',
      clientName: 'Viña Lonquén',
      observation: 'Caudalímetro y tablero.',
      lines: [
        QuoteLine(name: 'Caudalímetro', quantity: 1, unitPrice: 9600000),
      ],
    ),
    const KildeQuote(
      id: 'q-1033',
      number: 'COT-1033 · Segunda etapa pivotes',
      status: 'accepted',
      total: 15400000,
      version: 3,
      validUntil: '2026-11-30',
      receptionConfirmed: true,
      responseOn: '2026-10-12',
      poNumber: 'OC-4412',
      poReceivedOn: '2026-10-18',
      poNet: 15400000,
      immutable: true,
      opportunityId: 'opp-3',
      poFile: '/media/client_po/oc-4412.pdf',
      lines: [
        QuoteLine(
          name: 'Datalogger de pivote',
          quantity: 12,
          unitPrice: 1100000,
        ),
        QuoteLine(name: 'Puesta en marcha', quantity: 1, unitPrice: 2200000),
      ],
    ),
    const KildeQuote(
      id: 'q-1020',
      number: 'COT-1020 · Pivote norte',
      status: 'objected',
      objection: 'El comité pide bajar la puesta en marcha.',
      total: 22100000,
      version: 1,
      opportunityId: 'opp-6',
    ),
    const KildeQuote(
      id: 'q-1080',
      number: 'COT-1080 · Consorcio Riego Ñuble',
      status: 'sent',
      total: 11800000,
      version: 1,
      validUntil: '2026-10-01',
      opportunityId: 'opp-4',
      clientName: 'Consorcio Riego Ñuble',
      observation: 'Aforo y estación. La vigencia ya venció.',
      lines: [
        QuoteLine(
          name: 'Estación meteorológica',
          quantity: 1,
          unitPrice: 11800000,
        ),
      ],
    ),
    const KildeQuote(
      id: 'q-1101',
      number: 'COT-1101 · Pivote norte',
      status: 'accepted',
      total: 21000000,
      version: 1,
      validUntil: '2026-12-20',
      receptionConfirmed: true,
      responseOn: '2026-11-18',
      opportunityId: 'opp-6',
      clientName: 'Agrícola Los Aromos',
      observation: 'Caudalímetro del pivote norte, sin OC todavía.',
      lines: [
        QuoteLine(
          name: 'Caudalímetro de pivote',
          quantity: 1,
          unitPrice: 21000000,
        ),
      ],
    ),
  ];

  final Map<String, List<QuoteVersion>> _versionChains = {
    'q-1042': [
      const QuoteVersion(
        id: 'q-1042-v1',
        version: 1,
        status: 'sent',
        validUntil: '2026-11-30',
        subtotal: 18800000,
        total: 18800000,
        items: [
          QuoteVersionItem(
            productId: 'p-logger',
            productName: 'Datalogger de pozo',
            quantity: 1,
            unitPrice: 9800000,
            total: 9800000,
          ),
          QuoteVersionItem(
            productId: 'p-start',
            productName: 'Puesta en marcha',
            quantity: 1,
            unitPrice: 9000000,
            total: 9000000,
          ),
        ],
      ),
      const QuoteVersion(
        id: 'q-1042',
        version: 2,
        status: 'draft',
        validUntil: '2026-12-15',
        subtotal: 28600000,
        total: 28600000,
        items: [
          QuoteVersionItem(
            productId: 'p-logger',
            productName: 'Datalogger de pozo',
            quantity: 2,
            unitPrice: 9800000,
            total: 19600000,
          ),
          QuoteVersionItem(
            productId: 'p-start',
            productName: 'Puesta en marcha',
            quantity: 1,
            unitPrice: 9000000,
            total: 9000000,
          ),
        ],
        diff: QuoteVersionDiff(
          changed: [
            QuoteFieldChange(
              productId: 'p-logger',
              productName: 'Datalogger de pozo',
              field: 'quantity',
              before: '1',
              after: '2',
            ),
          ],
          totalBefore: 18800000,
          totalAfter: 28600000,
          validUntilBefore: '2026-11-30',
          validUntilAfter: '2026-12-15',
        ),
      ),
    ],
  };

  final List<KildeRfi> _rfis = [
    const KildeRfi(
      id: 'rfi-1',
      number: 'RFI-14',
      question: '¿La caseta de Lonquén tiene energía trifásica estable?',
      blocking: true,
      status: 'open',
      quotationId: 'q-1051',
      opportunityId: 'opp-2',
    ),
    const KildeRfi(
      id: 'rfi-2',
      number: 'RFI-9',
      question: '¿El estanque de San Nicolás tiene tapa visitable?',
      blocking: false,
      status: 'answered',
      answer: 'Sí, tapa de 60 cm al lado norte.',
      opportunityId: 'opp-5',
      answers: [
        KildeRfiAnswer(
          id: 'ans-2',
          answer: 'Sí, tapa de 60 cm al lado norte.',
          answeredBy: 'Carmen Sepúlveda',
          answeredAt: '2026-11-04',
        ),
      ],
    ),
    const KildeRfi(
      id: 'rfi-3',
      number: 'RFI-3',
      question: '¿El gabinete cabe en la caseta de bombeo?',
      status: 'closed',
      answer: 'Sí, quedan 40 cm libres.',
      opportunityId: 'opp-3',
      answers: [
        KildeRfiAnswer(
          id: 'ans-3',
          answer: 'Sí, quedan 40 cm libres.',
          answeredBy: 'Héctor Muñoz',
          answeredAt: '2026-10-02',
        ),
      ],
    ),
  ];

  final List<LostReasonItem> _lost = [
    const LostReasonItem(id: 'lr-1', name: 'Precio'),
    const LostReasonItem(id: 'lr-2', name: 'Plazo de entrega'),
    const LostReasonItem(id: 'lr-3', name: 'Competencia local'),
    const LostReasonItem(id: 'lr-4', name: 'Sin presupuesto'),
  ];

  final Set<String> _derived = {'opp-7'};

  @override
  Future<KildeIndicators> kildeIndicators() async {
    final open = _opportunities.where((item) => !item.isWon && !item.isLost);
    final sales = _quotes.where((item) => item.acceptedWithPo);
    return KildeIndicators(
      contacted: _leads.where((lead) => !lead.notContacted).length,
      withRequirement: _leads
          .where((lead) => lead.requirementOutcome == 'with_requirement')
          .length,
      withoutRequirement: _leads
          .where((lead) => lead.requirementOutcome == 'without_requirement')
          .length,
      notContacted: _leads.where((lead) => lead.notContacted).length,
      quotesWithResponse: _quotes
          .where(
            (item) => const {
              'accepted',
              'objected',
              'rejected',
            }.contains(item.status),
          )
          .length,
      quotesWithoutResponse: _quotes
          .where((item) => item.status == 'sent')
          .length,
      quotesAccepted: _quotes.where((item) => item.status == 'accepted').length,
      quotesObjected: _quotes.where((item) => item.status == 'objected').length,
      quotesRejected: _quotes.where((item) => item.status == 'rejected').length,
      salesCount: sales.length,
      salesNet: sales.fold<double>(0, (sum, item) => sum + (item.poNet ?? 0)),
      weighted: open.fold<double>(0, (sum, item) => sum + item.weightedValue),
      missingNext: open
          .where((item) => (item.nextActionType ?? '').isEmpty)
          .length,
      overdue: 1,
      openRfis: _rfis.where((item) => item.isOpen).length,
      openRfiPeople: _openRfiPeople(),
      periodLabel: '1 nov 2026 – 30 nov 2026',
    );
  }

  List<KildeOpenRfiPerson> _openRfiPeople() {
    final open = _rfis.where((item) => item.isOpen).toList();
    if (open.isEmpty) return const [];
    final grouped = <String, List<KildeRfi>>{};
    for (final row in open) {
      final key = (row.assignedToName ?? '').isEmpty
          ? 'Sin asignar'
          : row.assignedToName!;
      grouped.putIfAbsent(key, () => []).add(row);
    }
    return [
      for (final entry in grouped.entries)
        KildeOpenRfiPerson(
          name: entry.key,
          count: entry.value.length,
          since: entry.value.first.assignedAt,
          opportunities: [
            for (final row in entry.value)
              if ((row.opportunityTitle ?? row.opportunityId ?? '').isNotEmpty)
                row.opportunityTitle ?? row.opportunityId!,
          ],
        ),
    ];
  }

  final List<SalesRoute> _routes = [
    const SalesRoute(
      id: 'route-demo-1',
      name: 'Primer contacto',
      description: 'Llamada, correo de seguimiento e insistencia.',
      steps: [
        SalesRouteStep(stepType: 'CALL', title: 'Llamar a {nombre}'),
        SalesRouteStep(
          dayOffset: 2,
          stepType: 'EMAIL',
          title: 'Correo de seguimiento',
          subject: 'Seguimiento · {empresa}',
          body: 'Hola {nombre}, te escribe {ejecutivo}.',
        ),
        SalesRouteStep(
          dayOffset: 5,
          stepType: 'WHATSAPP',
          title: 'Escribir por WhatsApp',
          condition: 'NO_CONTACT',
        ),
      ],
    ),
    const SalesRoute(
      id: 'route-demo-2',
      name: 'Prospección con reunión',
      description: 'Reunión con Meet, WhatsApp de confirmación y nota.',
      target: 'LEAD',
      ownerId: 1,
      ownerName: 'Tú',
      steps: [
        SalesRouteStep(
          stepType: 'MEETING',
          title: 'Reunión de diagnóstico con {nombre}',
          durationMinutes: 45,
        ),
        SalesRouteStep(
          dayOffset: 1,
          stepType: 'WHATSAPP',
          title: 'Confirmar reunión',
          body: 'Hola {nombre}, te confirmo nuestra reunión.',
        ),
        SalesRouteStep(
          dayOffset: 1,
          stepType: 'KEEP',
          title: 'Preparar propuesta {empresa}',
        ),
      ],
    ),
  ];

  @override
  Future<List<SalesRoute>> salesRoutes() async => List.of(_routes);

  @override
  Future<SalesRoute> saveSalesRoute(
    Map<String, dynamic> body, {
    String? id,
  }) async {
    final route = SalesRoute.fromJson({
      ...body,
      'id': id ?? 'route-demo-${_routes.length + 1}',
      'owner_id': body['team'] == true ? null : 1,
    });
    _routes.removeWhere((item) => item.id == route.id);
    _routes.add(route);
    return route;
  }

  @override
  Future<void> archiveSalesRoute(String id) async =>
      _routes.removeWhere((item) => item.id == id);

  final Map<String, List<SalesRouteEnrollment>> _enrollments = {};

  @override
  Future<List<SalesRouteEnrollment>> opportunityRoutes(
    String opportunityId,
  ) async => List.of(_enrollments[opportunityId] ?? const []);

  @override
  Future<List<SalesRouteEnrollment>> leadRoutes(String leadId) async =>
      List.of(_enrollments['lead-$leadId'] ?? const []);

  @override
  Future<void> enrollInRoute(String opportunityId, String routeId) async =>
      _fixtureEnroll(opportunityId, routeId);

  @override
  Future<void> enrollLeadInRoute(String leadId, String routeId) async =>
      _fixtureEnroll('lead-$leadId', routeId);

  void _fixtureEnroll(String key, String routeId) {
    final route = _routes.firstWhere((item) => item.id == routeId);
    final now = DateTime.now();
    final list = _enrollments.putIfAbsent(key, () => []);
    list.insert(
      0,
      SalesRouteEnrollment(
        id: 'enr-${list.length + 1}-$key',
        routeName: route.name,
        status: 'ACTIVE',
        startedAt: now,
        contact: const RouteContact(
          name: 'Contacto demo',
          email: 'contacto@demo.cl',
          phone: '+56911112222',
        ),
        runs: [
          for (final (date, step) in routePlan(route, now))
            SalesRouteRun(
              id: 'run-${list.length}-${route.steps.indexOf(step)}-$key',
              stepType: step.stepType,
              title: step.title,
              dayOffset: step.dayOffset,
              emailMode: step.emailMode,
              durationMinutes: step.durationMinutes,
              withMeet: step.withMeet,
              body: step.body,
              subject: step.subject,
              recipient: 'contacto@demo.cl',
              status: step.dayOffset == 0 ? 'TASK' : 'PENDING',
              dueAt: date,
            ),
        ],
      ),
    );
  }

  void _replaceRun(String runId, SalesRouteRun Function(SalesRouteRun) change) {
    for (final list in _enrollments.values) {
      for (final (index, item) in list.indexed) {
        if (!item.runs.any((run) => run.id == runId)) continue;
        final runs = [
          for (final run in item.runs)
            if (run.id == runId) change(run) else run,
        ];
        final open = runs.any(
          (r) => r.status == 'TASK' || r.status == 'PENDING',
        );
        list[index] = SalesRouteEnrollment(
          id: item.id,
          routeName: item.routeName,
          status: open ? item.status : 'DONE',
          startedAt: item.startedAt,
          contact: item.contact,
          runs: runs,
        );
      }
    }
  }

  SalesRouteRun _closedRun(
    SalesRouteRun run, {
    required String status,
    String result = '',
    String meetUrl = '',
    String externalUrl = '',
  }) => SalesRouteRun(
    id: run.id,
    stepType: run.stepType,
    title: run.title,
    status: status,
    dayOffset: run.dayOffset,
    emailMode: run.emailMode,
    dueAt: run.dueAt,
    subject: run.subject,
    body: run.body,
    recipient: run.recipient,
    durationMinutes: run.durationMinutes,
    withMeet: run.withMeet,
    result: result,
    meetUrl: meetUrl,
    externalUrl: externalUrl,
    completedAt: DateTime.now(),
  );

  @override
  Future<SalesRouteRun> completeRouteRun(
    String runId,
    Map<String, dynamic> body,
  ) async {
    late SalesRouteRun done;
    _replaceRun(runId, (run) {
      final meeting = run.stepType == 'MEETING';
      final keep = run.stepType == 'KEEP' && body['local'] != true;
      return done = _closedRun(
        run,
        status: 'DONE',
        result: asString(body['result']),
        meetUrl: meeting && body['with_meet'] != false
            ? 'https://meet.google.com/demo-abcd-efg'
            : '',
        externalUrl: keep ? 'https://keep.google.com/#NOTE/demo' : '',
      );
    });
    return done;
  }

  @override
  Future<void> skipRouteRun(String runId, {String reason = ''}) async =>
      _replaceRun(
        runId,
        (run) => _closedRun(run, status: 'SKIPPED', result: reason),
      );

  @override
  Future<List<MyRouteRun>> myRouteRuns() async => [
    for (final entry in _enrollments.entries)
      for (final enrollment in entry.value)
        if (enrollment.isActive)
          for (final run in enrollment.runs)
            if (run.isOpen)
              MyRouteRun(
                run: run,
                routeName: enrollment.routeName,
                targetName: enrollment.contact.name,
                leadId: entry.key.startsWith('lead-')
                    ? entry.key.substring(5)
                    : null,
                opportunityId: entry.key.startsWith('lead-') ? null : entry.key,
                contact: enrollment.contact,
              ),
  ];

  @override
  Future<MeetingResult> scheduleMeeting({
    String? leadId,
    String? opportunityId,
    required String title,
    required DateTime start,
    int minutes = 30,
    List<String> attendees = const [],
    bool withMeet = true,
    String description = '',
    String calendarId = '',
  }) async => MeetingResult(
    meetUrl: withMeet ? 'https://meet.google.com/demo-abcd-efg' : '',
    eventUrl: 'https://calendar.google.com/',
    start: start,
  );

  @override
  Future<void> stopRouteEnrollment(String enrollmentId) async {
    for (final list in _enrollments.values) {
      for (final (index, item) in list.indexed) {
        if (item.id != enrollmentId) continue;
        list[index] = SalesRouteEnrollment(
          id: item.id,
          routeName: item.routeName,
          status: 'STOPPED',
          stopReason: 'Detenida a mano.',
          startedAt: item.startedAt,
          contact: item.contact,
          runs: [
            for (final run in item.runs)
              if (run.isOpen || run.status == 'PENDING')
                _closedRun(run, status: 'CANCELLED')
              else
                run,
          ],
        );
      }
    }
  }

  @override
  Future<void> sendRouteEmail(
    String runId, {
    required String to,
    required String subject,
    required String body,
  }) async => _replaceRun(runId, (run) => _closedRun(run, status: 'SENT'));

  @override
  Future<List<KildeAccessRequest>> kildeAccessRequests() async => const [];

  @override
  Future<void> approveAccessRequest(int id, String roleCode) async {}

  @override
  Future<void> rejectAccessRequest(int id) async {}

  final List<KildeEditGrant> _grants = [];

  @override
  Future<List<KildeEditGrant>> editGrants() async => List.unmodifiable(_grants);

  @override
  Future<void> createEditGrant({
    required String granteeId,
    required EditGrantScope scope,
    String? targetUserId,
    String? validUntil,
  }) async {
    _grants.add(
      KildeEditGrant(
        id: 'g${_grants.length + 1}',
        granteeId: granteeId,
        granteeLabel: 'Persona $granteeId',
        scope: scope,
        targetUserId: targetUserId,
        targetUserLabel: targetUserId == null ? null : 'Persona $targetUserId',
        validUntil: validUntil,
      ),
    );
  }

  @override
  Future<void> revokeEditGrant(String id) async =>
      _grants.removeWhere((grant) => grant.id == id);

  @override
  Future<void> deriveCase(
    String opportunityId, {
    required String granteeId,
    required bool reassign,
  }) async {
    final deal = _opportunities.where((o) => o.id == opportunityId).firstOrNull;
    _grants.add(
      KildeEditGrant(
        id: 'g${_grants.length + 1}',
        granteeId: granteeId,
        granteeLabel: 'Persona $granteeId',
        scope: EditGrantScope.caseScope,
        opportunityId: opportunityId,
        fromStageId: deal?.stageId,
      ),
    );
  }

  @override
  Future<void> setStageDerivation(String id, {required bool allows}) async {
    final index = _stages.indexWhere((s) => s.id == id);
    if (index < 0) return;
    final s = _stages[index];
    _stages[index] = OpportunityStageItem(
      id: s.id,
      name: s.name,
      description: s.description,
      order: s.order,
      probability: s.probability,
      color: s.color,
      isClosed: s.isClosed,
      isWon: s.isWon,
      isVisible: s.isVisible,
      allowsDerivation: allows,
    );
  }

  @override
  Future<List<KildeMember>> kildeTeam() async {
    return [
      _member(
        'Josefa Lagos',
        overdue: 0,
        week: 6,
        agenda: const ['Reunión · Junta APR Valle del Itata, 11:00'],
      ),
      _member(
        'Martín Soto',
        overdue: 1,
        week: 3,
        agenda: const ['Llamada · Viña Lonquén, confirmar energía trifásica'],
      ),
    ];
  }

  KildeMember _member(
    String name, {
    required int overdue,
    required int week,
    required List<String> agenda,
  }) {
    final mine = _opportunities.where((item) => item.assignedToName == name);
    final open = mine.where((item) => !item.isWon && !item.isLost);
    return KildeMember(
      userId: name,
      name: name,
      openOpportunities: open.length,
      weightedValue: open.fold<double>(
        0,
        (sum, item) => sum + item.weightedValue,
      ),
      missingNext: open
          .where((item) => (item.nextActionType ?? '').isEmpty)
          .length,
      overdue: overdue,
      wonPeriod: mine.where((item) => item.isWon).length,
      weekActivities: week,
      todayAgenda: agenda,
    );
  }

  @override
  Future<List<KildeRenewal>> kildeRenewals() async => const [
    KildeRenewal(
      id: 'ct-1',
      title: 'Mantención anual de telemetría',
      clientName: 'APR Valle del Itata',
      clientId: 'cli-1',
      endDate: '2026-12-15',
      contractNumber: 'CT-2024-18',
      contractType: 'Mantención',
      autoRenewal: true,
    ),
    KildeRenewal(
      id: 'ct-2',
      title: 'SLA de calibración de caudal',
      clientName: 'Viña Lonquén',
      clientId: 'cli-2',
      endDate: '2026-11-30',
      contractNumber: 'CT-2025-04',
      contractType: 'Servicio',
    ),
  ];

  @override
  Future<String> openRenewal(String contractId) async {
    final id = 'opp-ren-$contractId';
    if (_opportunities.every((item) => item.id != id)) {
      _opportunities.insert(
        0,
        OpportunityItem(
          id: id,
          title: 'Renovación $contractId',
          description: 'Oportunidad abierta desde el aviso de vencimiento.',
          stageId: 'st-1',
          stageName: 'Prospección',
          clientName: contractId == 'ct-2'
              ? 'Viña Lonquén'
              : 'APR Valle del Itata',
          clientId: contractId == 'ct-2' ? 'cli-2' : 'cli-1',
          estimatedValue: 4200000,
          weightedValue: 420000,
          probability: 10,
          expectedCloseDate: '2026-12-31',
          nextActionAt: '2026-11-27T10:00:00',
          nextActionType: 'CALL',
          assignedToName: 'Josefa Lagos',
        ),
      );
    }
    return id;
  }

  @override
  Future<Map<String, dynamic>> client360(String clientId) async {
    final opps = _opportunities
        .where((item) => item.clientId == clientId)
        .toList();
    final name = opps.isEmpty
        ? 'Cliente $clientId'
        : (opps.first.clientName ?? clientId);
    final ids = opps.map((item) => item.id).toSet();
    const quoteLabels = {
      'draft': 'Borrador',
      'sent': 'Enviada',
      'accepted': 'Aceptada',
      'objected': 'Objetada',
      'rejected': 'Rechazada',
    };
    final quotes = _quotes.where((item) => ids.contains(item.opportunityId));
    final derived = opps.any((item) => _derived.contains(item.id));
    final accepted = quotes.any((item) => item.status == 'accepted');
    final withPo = quotes.any((item) => (item.poNumber ?? '').isNotEmpty);
    return {
      'client': {
        'id': clientId,
        'name': name,
        'commercial_status': accepted || withPo ? 'CLIENT' : 'PROSPECT',
        'po_validated_at': withPo ? '2026-12-01T12:00:00-03:00' : null,
      },
      'contacts': [
        {
          'id': 'contact-$clientId',
          'first_name': 'Ana',
          'last_name': 'Soto',
          'email': 'ana.soto@example.com',
          'phone': '+56911112222',
          'contact_type': 'PRIMARY',
          'decision_maker': true,
          'job_title_name': 'Jefa de riego',
        },
      ],
      'opportunities': [
        for (final item in opps)
          {'id': item.id, 'title': item.title, 'stage_name': item.stageName},
      ],
      'quotations': [
        for (final item in quotes)
          {
            'id': item.id,
            'status': quoteLabels[item.status] ?? item.status,
            'version': item.version,
          },
      ],
      'purchase_orders': [
        for (final item in quotes)
          if ((item.poNumber ?? '').isNotEmpty)
            {'client_po_number': item.poNumber},
      ],
      'surveys': [
        for (final item in opps)
          if ((item.surveyId ?? '').isNotEmpty)
            {'id': item.surveyId, 'title': 'Levantamiento ${item.title}'},
      ],
      'rfis': [
        for (final item in _rfis)
          if (ids.contains(item.opportunityId)) {'question': item.question},
      ],
      'derivation': {
        'status': derived ? 'derived' : 'pending_derivation',
      },
      'milestones': derived ? _demoMilestones() : const <Map<String, String>>[],
      'follow_up': [
        for (final item in opps)
          if (item.nextActionLabel != null)
            {'description': '${item.title}: ${item.nextActionLabel}'},
      ],
      'contracts': [
        if (clientId == 'cli-1') {'title': 'CT-2024-18 · Mantención anual'},
        if (clientId == 'cli-2')
          {'title': 'CT-2025-04 · Calibración de caudal'},
      ],
      'nps': clientId == 'cli-1'
          ? {'latest_score': 9, 'count': 2}
          : {'latest_score': 7, 'count': 1},
    };
  }

  @override
  Future<void> linkLevantamiento({
    required String surveyId,
    required String opportunityId,
  }) async {
    final index = _opportunities.indexWhere((item) => item.id == opportunityId);
    if (index >= 0) {
      _opportunities[index] = _touch(
        _opportunities[index],
        surveyId: surveyId,
      );
    }
  }

  @override
  Future<String> openLevantamiento({
    required String opportunityId,
    required String title,
    String? quoteResponseOn,
    String? openQuestions,
    String? resolutionMeetingOn,
    bool? resolutionMeetingDone,
    String? plantId,
  }) async {
    final index = _opportunities.indexWhere((item) => item.id == opportunityId);
    // El primero conserva el id de siempre; los siguientes (otros puntos de
    // captación) llevan un número, porque una oportunidad puede tener varios.
    final first = index < 0 || (_opportunities[index].surveyId ?? '').isEmpty;
    final surveyId = first
        ? 'sv-$opportunityId'
        : 'sv-$opportunityId-${DateTime.now().microsecondsSinceEpoch}';
    if (index >= 0) {
      _opportunities[index] = _touch(
        _opportunities[index],
        surveyId: surveyId,
      );
    }
    return surveyId;
  }

  @override
  Future<void> uploadClientPoFile({
    required String quotationId,
    required List<int> bytes,
    required String filename,
  }) async {
    final index = _quotes.indexWhere((item) => item.id == quotationId);
    if (index < 0) return;
    _quotes[index] = _retouch(_quotes[index], poFile: filename);
  }

  @override
  Future<List<KildeRfi>> rfis() async => List.unmodifiable(_rfis);

  @override
  Future<void> createRfi({
    required String question,
    required bool blocking,
    String? clientId,
    String? opportunityId,
    String? quotationId,
  }) async {
    _rfis.insert(
      0,
      KildeRfi(
        id: 'rfi-${++_seq}',
        number: 'RFI-$_seq',
        question: question,
        blocking: blocking,
        status: 'open',
        opportunityId: opportunityId,
        quotationId: quotationId,
      ),
    );
  }

  @override
  Future<void> answerRfi({required String id, required String answer}) async {
    _replaceRfi(id, (current) {
      final row = KildeRfiAnswer(
        id: 'ans-${++_seq}',
        answer: answer,
        answeredBy: 'Josefa Lagos',
        answeredAt: _today(),
      );
      return _copyRfi(
        current,
        status: 'answered',
        answer: answer,
        answers: [...current.answers, row],
      );
    });
  }

  @override
  Future<void> assignRfi({required String id, required String userId}) async {
    _replaceRfi(
      id,
      (current) => _copyRfi(
        current,
        status: 'assigned',
        assignedToId: userId,
        assignedToName: userId,
      ),
    );
  }

  @override
  Future<void> closeRfi(String id) async {
    _replaceRfi(id, (current) => _copyRfi(current, status: 'closed'));
  }

  @override
  Future<void> reopenRfi({required String id, required String reason}) async {
    _replaceRfi(
      id,
      (current) => _copyRfi(
        current,
        status: 'reopened',
        reopenReason: reason,
      ),
    );
  }

  void _replaceRfi(String id, KildeRfi Function(KildeRfi current) build) {
    final index = _rfis.indexWhere((item) => item.id == id);
    if (index < 0) return;
    _rfis[index] = build(_rfis[index]);
  }

  KildeRfi _copyRfi(
    KildeRfi current, {
    String? status,
    String? answer,
    String? reopenReason,
    String? assignedToId,
    String? assignedToName,
    List<KildeRfiAnswer>? answers,
  }) {
    return KildeRfi(
      id: current.id,
      question: current.question,
      number: current.number,
      status: status ?? current.status,
      blocking: current.blocking,
      answer: answer ?? current.answer,
      reopenReason: reopenReason ?? current.reopenReason,
      assignedToId: assignedToId ?? current.assignedToId,
      assignedToName: assignedToName ?? current.assignedToName,
      assignedAt: current.assignedAt,
      quotationId: current.quotationId,
      opportunityId: current.opportunityId,
      opportunityTitle: current.opportunityTitle,
      answers: answers ?? current.answers,
    );
  }

  @override
  Future<List<KildeQuote>> quotations({String? opportunityId}) async {
    final rows = opportunityId == null || opportunityId.isEmpty
        ? _quotes
        : _quotes.where((item) => item.opportunityId == opportunityId);
    return List.unmodifiable(rows);
  }

  @override
  Future<KildeQuote> quotation(String id) async {
    for (final row in _quotes) {
      if (row.id == id) return row;
    }
    throw const ApiError(message: 'No encontramos esta cotización.');
  }

  @override
  Future<KildeQuote> createQuotation(QuoteDraft draft) async {
    final quote = KildeQuote(
      id: 'q-${++_seq}',
      number: 'COT-$_seq · ${draft.clientName}',
      clientName: draft.clientName,
      observation: draft.glosa,
      discountStatus: draft.discount > 0 ? 'pending' : '',
      total: draft.total,
      validUntil: draft.validUntil,
      opportunityId: draft.opportunityId,
      lines: [
        QuoteLine(
          name: draft.glosa,
          quantity: draft.quantity,
          unitPrice: draft.unitPrice,
          discount: draft.discount,
        ),
      ],
    );
    _quotes.insert(0, quote);
    _store?.surveys[draft.surveyId]?['quotation_id'] = quote.id;
    return quote;
  }

  @override
  Future<void> saveQuotationVersion({
    required String id,
    required String validUntil,
    required double total,
    List<Map<String, dynamic>>? items,
  }) async {
    final index = _quotes.indexWhere((item) => item.id == id);
    if (index < 0) return;
    final current = _quotes[index];
    _quotes[index] = _retouch(current, immutable: true);
    final lines = <QuoteLine>[];
    for (final item in items ?? const <Map<String, dynamic>>[]) {
      lines.add(
        QuoteLine(
          name: asString(item['product_name'], fallback: 'Ítem'),
          productId: asStringOrNull(item['product']),
          quantity: asDoubleOrNull(item['quantity']) ?? 1,
          unitPrice: asDoubleOrNull(item['unit_price']) ?? 0,
          discount: asDoubleOrNull(item['discount_percentage']) ?? 0,
        ),
      );
    }
    final asksDiscount = (items ?? const <Map<String, dynamic>>[]).any(
      (item) => (asDoubleOrNull(item['discount_percentage']) ?? 0) > 0,
    );
    _quotes.insert(
      0,
      KildeQuote(
        id: 'q-${++_seq}',
        number: 'COT-$_seq',
        status: 'draft',
        discountStatus: asksDiscount ? 'pending' : '',
        total: total,
        version: current.version + 1,
        validUntil: validUntil.isEmpty ? current.validUntil : validUntil,
        parentId: current.id,
        opportunityId: current.opportunityId,
        clientId: current.clientId,
        clientName: current.clientName,
        observation: current.observation,
        lines: lines.isEmpty ? current.lines : lines,
      ),
    );
  }

  @override
  Future<List<int>> clientPoFile(String quotationId) async => const [
    0x25,
    0x50,
    0x44,
    0x46,
  ];

  @override
  Future<List<int>> quotationPdf(String id) async {
    return utf8.encode(quoteDocument(await quotation(id)));
  }

  /// La demo no lee el PDF: siempre devuelve la misma cotización de ejemplo.
  @override
  Future<NuboxPreview> nuboxPreview(NuboxPdf file) async {
    const number = '901';
    final duplicate = _quotes
        .where((item) => item.isNubox && item.externalNumber == number)
        .firstOrNull;
    return NuboxPreview.fromJson({
      ..._demoNuboxPreview,
      'duplicate_of': duplicate?.id,
    });
  }

  @override
  Future<KildeQuote> importNubox({
    required NuboxPdf file,
    required NuboxImportDraft draft,
  }) async {
    final repeated = _quotes.where(
      (item) => item.isNubox && item.externalNumber == draft.nuboxNumber,
    );
    if (repeated.isNotEmpty) {
      throw const ApiError(
        message: 'Ya se importó ese número de Nubox para el cliente.',
        statusCode: 409,
      );
    }
    final clientName = draft.clientId == 'cli-1' ? 'APR Valle del Itata' : null;
    final lines = [
      for (final line in draft.lines)
        QuoteLine(
          name: line.title,
          quantity: double.tryParse(line.quantity) ?? 1,
          unitPrice: double.tryParse(line.unitPrice) ?? 0,
          discount: double.tryParse(line.discountPercent) ?? 0,
          finalPrice: double.tryParse(line.total),
        ),
    ];
    final quote = KildeQuote(
      id: 'q-${++_seq}',
      number: 'Nubox ${draft.nuboxNumber}',
      status: 'sent',
      discountStatus:
          draft.lines.any(
            (line) => (double.tryParse(line.discountAmount) ?? 0) > 0,
          )
          ? 'pending'
          : '',
      total: double.tryParse(draft.totalAmount) ?? 0,
      validUntil: draft.validUntil.isEmpty ? null : draft.validUntil,
      opportunityId: draft.opportunityId,
      clientId: draft.clientId,
      clientName: clientName,
      observation: draft.observations,
      lines: lines,
      source: 'nubox_pdf',
      externalNumber: draft.nuboxNumber,
    );
    _quotes.insert(0, quote);
    return quote;
  }

  @override
  Future<List<int>> externalPdf(String id) async => const [
    0x25,
    0x50,
    0x44,
    0x46,
  ];

  @override
  Future<List<QuoteVersion>> quotationVersions(String id) async {
    for (final chain in _versionChains.values) {
      if (chain.any((row) => row.id == id)) {
        final copy = [...chain]..sort((a, b) => a.version.compareTo(b.version));
        return copy;
      }
    }
    final quote = await quotation(id);
    return [QuoteVersion.fromQuote(quote)];
  }

  @override
  Future<void> registerClientPo({
    required String quotationId,
    required String number,
    required String receivedOn,
    required String netAmount,
    List<int>? fileBytes,
    String? filename,
  }) async {
    final index = _quotes.indexWhere((item) => item.id == quotationId);
    if (index < 0) {
      throw const ApiError(message: 'No encontramos esta cotización.');
    }
    final current = _quotes[index];
    if (current.status != 'accepted') {
      throw const ApiError(
        message: 'La orden de compra solo se registra sobre una cotización aceptada.',
        statusCode: 400,
      );
    }
    if (number.trim().isEmpty ||
        netAmount.trim().isEmpty ||
        !isIsoDate(receivedOn)) {
      throw const ApiError(
        message: 'Indica número, fecha AAAA-MM-DD y monto neto.',
        statusCode: 400,
      );
    }
    final file = (filename ?? '').trim().isEmpty
        ? current.poFile
        : '/media/client_po/${filename!.trim()}';
    _quotes[index] = _retouch(
      current,
      status: 'accepted',
      poNumber: number.trim(),
      poReceivedOn: receivedOn.trim(),
      poNet: double.tryParse(netAmount.trim()) ?? current.poNet,
      poFile: file,
    );
    _markWon(current.opportunityId, poNet: double.tryParse(netAmount.trim()));
  }

  @override
  Future<void> uploadQuotationResource({
    required String quotationId,
    required String name,
    required List<int> bytes,
    required String filename,
    String? description,
  }) async {
    final exists = _quotes.any((item) => item.id == quotationId);
    if (!exists) {
      throw const ApiError(message: 'No encontramos esta cotización.');
    }
  }

  @override
  Future<KildeHandoff> derivationPreview(String opportunityId) async {
    final deal = _opportunities
        .where((item) => item.id == opportunityId)
        .firstOrNull;
    if (deal == null) {
      throw const ApiError(message: 'No encontramos esta oportunidad.');
    }
    final related = [
      for (final quote in _quotes)
        if (quote.opportunityId == opportunityId) quote,
    ];
    final quote = acceptedQuoteWithPo(related);
    final closed = [
      for (final rfi in _rfis)
        if (rfi.opportunityId == opportunityId && rfi.status == 'closed')
          KildeClosedRfi(
            id: rfi.id,
            question: rfi.question,
            answer: rfi.answer ?? '',
            answeredBy: rfi.history.lastOrNull?.answeredBy,
            answeredAt: rfi.history.lastOrNull?.answeredAt,
          ),
    ];
    return KildeHandoff(
      clientName: deal.clientName,
      contacts: _demoContacts[deal.clientId] ?? const [],
      wells: _demoWells[deal.clientId] ?? const [],
      quotation: quote == null ? null : '${quote.number} · ${clp(quote.total)}',
      equipment: [
        for (final line in quote?.lines ?? const <QuoteLine>[])
          '${line.quantity == line.quantity.roundToDouble() ? line.quantity.round() : line.quantity} × ${line.name}',
      ],
      surveyId: deal.surveyId,
      surveyTitle: (deal.surveyId ?? '').isEmpty
          ? null
          : 'Levantamiento ${deal.title}',
      closedRfis: closed,
    );
  }

  void _markWon(String? opportunityId, {double? poNet}) {
    if (opportunityId == null || opportunityId.isEmpty) return;
    final won = _stages.where((stage) => stage.isWon).firstOrNull;
    if (won == null) return;
    final index = _opportunities.indexWhere((item) => item.id == opportunityId);
    if (index < 0) return;
    final current = _opportunities[index];
    _opportunities[index] = _touch(
      current,
      stageId: won.id,
      stageName: won.name,
      probability: won.probability,
      actualValue: poNet ?? current.actualValue,
    );
    _activities
        .putIfAbsent(opportunityId, () => [])
        .insert(
          0,
          FollowUpItem(
            id: 'act-po-${++_seq}',
            description: 'OC registrada. La oportunidad quedó ganada.',
            activityType: 'STAGE_CHANGE',
            scheduledAt: DateTime.now(),
            isCompleted: true,
            createdByName: 'Josefa Lagos',
            assignedToName: 'Josefa Lagos',
            opportunityId: opportunityId,
          ),
        );
  }

  @override
  Future<void> quoteAction(
    String id,
    String action, [
    Map<String, dynamic>? body,
  ]) async {
    final index = _quotes.indexWhere((item) => item.id == id);
    if (index < 0) return;
    final current = _quotes[index];
    final today = _today();
    if (action == 'accept' && quoteIsExpired(current.validUntil)) {
      throw const ApiError(
        message: expiredQuoteAcceptDetail,
        statusCode: 400,
      );
    }
    if (action == 'register_client_po') {
      await registerClientPo(
        quotationId: id,
        number: '${body?['client_po_number'] ?? ''}',
        receivedOn: '${body?['client_po_received_on'] ?? today}',
        netAmount: '${body?['client_po_net_amount'] ?? ''}',
      );
      return;
    }
    _quotes[index] = switch (action) {
      'send' => _retouch(current, status: 'sent'),
      'confirm_reception' => _retouch(current, receptionConfirmed: true),
      'accept' => _retouch(current, status: 'accepted', responseOn: today),
      'object' => _retouch(
        current,
        status: 'objected',
        objection: '${body?['objection'] ?? ''}',
        responseOn: today,
      ),
      'reject' => _retouch(
        current,
        status: 'rejected',
        rejectionReason: '${body?['rejection_reason'] ?? ''}',
        responseOn: today,
      ),
      'approve_discount' => _retouch(current, discountStatus: 'approved'),
      'reject_discount' => _retouch(current, discountStatus: 'rejected'),
      _ => current,
    };
  }

  List<Map<String, String>> _demoMilestones() => const [
    {
      'channel': 'strom_install',
      'at': '2026-10-28',
      'description': 'Instalación en terreno',
      'assigned_to_name': 'Héctor Muñoz',
    },
    {
      'channel': 'strom_commissioning',
      'at': '2026-11-03',
      'description': 'Puesta en marcha y datos en plataforma',
      'assigned_to_name': 'Héctor Muñoz',
    },
    {
      'channel': 'strom_handover',
      'at': '2026-11-10',
      'description': 'Entrega del proyecto',
      'assigned_to_name': 'Josefa Lagos',
    },
    {
      'channel': 'strom_ikolu_training',
      'at': '2026-11-18',
      'description': 'Capacitación Ikolu',
      'assigned_to_name': 'Martín Soto',
    },
  ];

  @override
  Future<List<LostReasonItem>> lostReasons() async => List.unmodifiable(_lost);

  @override
  Future<void> createLostReason(String name) async {
    _lost.add(LostReasonItem(id: 'lr-${++_seq}', name: name));
  }

  @override
  Future<String> deriveToStrom(String opportunityId) async {
    _derived.add(opportunityId);
    final index = _opportunities.indexWhere((item) => item.id == opportunityId);
    if (index >= 0) {
      _opportunities[index] = _touch(
        _opportunities[index],
        derivationStatus: 'derived',
        stromProjectId: 'proy-$opportunityId',
      );
    }
    _activities
        .putIfAbsent(opportunityId, () => [])
        .insert(
          0,
          FollowUpItem(
            id: 'act-${++_seq}',
            description: 'Derivada a Strøm. Proyecto proy-$opportunityId.',
            activityType: 'NOTE',
            createdByName: 'Josefa Lagos',
          ),
        );
    return 'proy-$opportunityId';
  }

  OpportunityItem _touch(
    OpportunityItem prev, {
    String? title,
    String? description,
    String? stageId,
    String? stageName,
    String? clientId,
    double? estimatedValue,
    double? actualValue,
    double? weightedValue,
    double? probability,
    String? expectedCloseDate,
    String? surveyId,
    String? derivationStatus,
    String? stromProjectId,
    String? lostReasonId,
    String? lostReasonName,
    String? lostReasonText,
    OpportunityExtras? extras,
  }) {
    return OpportunityItem(
      pointsCount: extras?.points ?? prev.pointsCount,
      region: extras?.region ?? prev.region,
      commune: extras?.commune ?? prev.commune,
      sectorId: extras != null ? extras.sectorId : prev.sectorId,
      requiresSurvey: extras?.requiresSurvey ?? prev.requiresSurvey,
      id: prev.id,
      title: title ?? prev.title,
      description: description ?? prev.description,
      stageId: stageId ?? prev.stageId,
      stageName: stageName ?? prev.stageName,
      clientId: clientId ?? prev.clientId,
      clientName: prev.clientName,
      leadId: prev.leadId,
      leadName: prev.leadName,
      estimatedValue: estimatedValue ?? prev.estimatedValue,
      actualValue: actualValue ?? prev.actualValue,
      weightedValue: weightedValue ?? prev.weightedValue,
      expectedCloseDate: expectedCloseDate ?? prev.expectedCloseDate,
      closedAt: prev.closedAt,
      assignedToName: prev.assignedToName,
      nextActionAt: prev.nextActionAt,
      nextActionType: prev.nextActionType,
      surveyId: surveyId ?? prev.surveyId,
      derivationStatus: derivationStatus ?? prev.derivationStatus,
      stromProjectId: stromProjectId ?? prev.stromProjectId,
      lostReasonId: lostReasonId ?? prev.lostReasonId,
      lostReasonName: lostReasonName ?? prev.lostReasonName,
      lostReasonText: lostReasonText ?? prev.lostReasonText,
      probability: probability ?? prev.probability,
    );
  }

  KildeQuote _retouch(
    KildeQuote current, {
    String? status,
    String? discountStatus,
    String? poNumber,
    double? poNet,
    String? poReceivedOn,
    String? poFile,
    bool? immutable,
    String? objection,
    String? rejectionReason,
    bool? receptionConfirmed,
    String? responseOn,
  }) {
    return KildeQuote(
      id: current.id,
      number: current.number,
      status: status ?? current.status,
      discountStatus: discountStatus ?? current.discountStatus,
      poNumber: poNumber ?? current.poNumber,
      total: current.total,
      version: current.version,
      validUntil: current.validUntil,
      objection: objection ?? current.objection,
      rejectionReason: rejectionReason ?? current.rejectionReason,
      receptionConfirmed: receptionConfirmed ?? current.receptionConfirmed,
      responseOn: responseOn ?? current.responseOn,
      opportunityId: current.opportunityId,
      parentId: current.parentId,
      immutable: immutable ?? current.immutable,
      poReceivedOn: poReceivedOn ?? current.poReceivedOn,
      poNet: poNet ?? current.poNet,
      poFile: poFile ?? current.poFile,
      clientId: current.clientId,
      clientName: current.clientName,
      observation: current.observation,
      lines: current.lines,
      source: current.source,
      externalNumber: current.externalNumber,
    );
  }

  String _today() {
    final today = DateTime.now();
    final month = today.month.toString().padLeft(2, '0');
    final day = today.day.toString().padLeft(2, '0');
    return '${today.year}-$month-$day';
  }
}

/// Vista previa de ejemplo (datos inventados) con la forma del API.
const _demoNuboxPreview = <String, dynamic>{
  'parsed': {
    'nubox_number': '901',
    'client_name': 'APR VALLE DEL ITATA',
    'client_rut': '65.111.111-1',
    'issue_date': '2026-12-10',
    'valid_until': '2027-01-11',
    'address': 'Camino a Coelemu km 4',
    'commune': 'Quillón',
    'observations': 'Pago a 30 días.',
    'lines': [
      {
        'position': 1,
        'title': 'Registro de obra',
        'code': 'COD127',
        'description': 'Registro en software.\nSegunda fila.',
        'quantity': '2',
        'unit': 'UNID',
        'unit_price': '353000',
        'discount_amount': '141200',
        'discount_percent': '20.00',
        'tax_indicator': 'AF',
        'is_exempt': false,
        'total': '564800',
      },
      {
        'position': 2,
        'title': 'Monitoreo',
        'code': null,
        'description': 'Servicio anual.',
        'quantity': '12',
        'unit': 'MES',
        'unit_price': '49812',
        'discount_amount': '0',
        'discount_percent': '0.00',
        'tax_indicator': 'AF',
        'is_exempt': false,
        'total': '597744',
      },
    ],
    'net_amount': '1162544',
    'exempt_amount': '0',
    'tax_amount': '220883',
    'tax_rate': '19',
    'total_amount': '1383427',
  },
  'client_suggestion': {
    'match': 'client',
    'client_id': 'cli-1',
    'name': 'APR Valle del Itata',
    'rut': '65111111-1',
    'commercial_status': 'CLIENT',
  },
  'warnings': [
    {
      'code': 'missing_field',
      'field': 'address',
      'message': 'Demo: revisa la dirección antes de guardar.',
    },
  ],
  'duplicate_of': null,
};
