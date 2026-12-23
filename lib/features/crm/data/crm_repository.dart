import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:nereus_app/core/json_util.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/google_contact.dart';
import 'package:nereus_app/features/crm/domain/kilde_edit_grant.dart';
import 'package:nereus_app/features/crm/domain/sales_routes.dart';
import 'package:nereus_app/features/crm/domain/contact_channel.dart';
import 'package:nereus_app/features/crm/domain/job_title.dart';
import 'package:nereus_app/features/crm/domain/nubox_import.dart';
import 'package:nereus_app/features/crm/domain/pipeline_fields.dart';
import 'package:nereus_app/features/crm/domain/lead_calendar.dart';
import 'package:nereus_app/features/crm/domain/lead_funnel.dart';
import 'package:nereus_app/features/crm/domain/lead_links.dart';
import 'package:nereus_app/features/crm/domain/lead_pending.dart';
import 'package:nereus_app/features/crm/domain/weekly_summary.dart';
import 'package:nereus_app/features/crm/domain/lead_date_range.dart';
import 'package:nereus_app/features/crm/domain/lead_import.dart';
import 'package:nereus_app/features/crm/domain/lead_performance.dart';
import 'package:nereus_app/features/crm/domain/lead_requirement.dart';

/// Fecha civil de hoy en America/Santiago (YYYY-MM-DD).
///
/// Chile continental, regla IANA vigente desde 2019: horario de verano
/// UTC-3 desde el domingo en o después del 2 de septiembre a las 04:00 UTC
/// hasta el domingo en o después del 2 de abril a las 03:00 UTC; el resto
/// del año es UTC-4.
String kildeSantiagoDate([DateTime? now]) {
  final utc = (now ?? DateTime.now()).toUtc();
  final offset = _santiagoIsDaylight(utc)
      ? const Duration(hours: -3)
      : const Duration(hours: -4);
  final local = utc.add(offset);
  final year = local.year.toString().padLeft(4, '0');
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

DateTime _sundayOnOrAfter(int year, int month, int day) {
  final start = DateTime.utc(year, month, day);
  final delta = (DateTime.sunday - start.weekday) % 7;
  return DateTime.utc(year, month, day + delta);
}

bool _santiagoIsDaylight(DateTime utc) {
  final year = utc.year;
  final start = _sundayOnOrAfter(year, 9, 2).add(const Duration(hours: 4));
  final end = _sundayOnOrAfter(year, 4, 2).add(const Duration(hours: 3));
  return !utc.isBefore(start) || utc.isBefore(end);
}

class CrmRepository {
  CrmRepository({required Dio dio}) : _dio = dio;

  final Dio _dio;

  Never _rethrow(Object error, StackTrace stack) =>
      throw ApiError.fromAny(error, stack);

  Future<CrmDashboardSummary> summary({String? start, String? end}) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/crm/dashboard/summary/',
        queryParameters: {
          if (start != null && start.isNotEmpty) 'start': start,
          if (end != null && end.isNotEmpty) 'end': end,
        },
      );
      return CrmDashboardSummary.fromJson(response.data ?? const {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<LeadSourceItem>> leadSources() async {
    try {
      final response = await _dio.get<dynamic>(
        '/api/crm/lead-sources/',
        queryParameters: {'page_size': 100, 'ordering': 'name'},
      );
      return asResults(response.data).map(LeadSourceItem.fromJson).toList();
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<LeadSourceItem> createLeadSource({
    required String name,
    String? description,
    String? color,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/crm/lead-sources/',
        data: {
          'name': name,
          if (description != null) 'description': description,
          if (color != null) 'color': color,
        },
      );
      return LeadSourceItem.fromJson(response.data ?? const {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Edita una fuente: nombre, color o activo. Desactivar no borra la fuente.
  Future<LeadSourceItem> updateLeadSource({
    required String id,
    String? name,
    String? color,
    bool? isActive,
  }) async {
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        '/api/crm/lead-sources/$id/',
        data: {
          if (name != null) 'name': name,
          if (color != null) 'color': color,
          if (isActive != null) 'is_active': isActive,
        },
      );
      return LeadSourceItem.fromJson(response.data ?? const {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<JobTitleItem>> jobTitles() async {
    try {
      final response = await _dio.get<dynamic>(
        '/api/customers/job-titles/',
        queryParameters: {'page_size': 100, 'is_active': true},
      );
      return asResults(response.data).map(JobTitleItem.fromJson).toList();
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<JobTitleItem> createJobTitle(String name) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/customers/job-titles/',
        data: {'name': name, 'is_for_suppliers': false, 'is_active': true},
      );
      return JobTitleItem.fromJson(response.data ?? const {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<ContactChannelItem>> contactChannels() async {
    try {
      final response = await _dio.get<dynamic>(
        '/api/crm/contact-channels/',
        queryParameters: {'page_size': 100, 'is_active': true},
      );
      return asResults(
        response.data,
      ).map(ContactChannelItem.fromJson).toList();
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<ContactChannelItem> createContactChannel(String name) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/crm/contact-channels/',
        data: {'name': name},
      );
      return ContactChannelItem.fromJson(response.data ?? const {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> renameContactChannel(String id, String name) async {
    try {
      await _dio.patch<dynamic>(
        '/api/crm/contact-channels/$id/',
        data: {'name': name},
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> deleteContactChannel(String id) async {
    try {
      await _dio.delete<dynamic>('/api/crm/contact-channels/$id/');
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<LeadItem>> leads({
    String? status,
    String? search,
    String? sourceId,
    String? createdFrom,
    String? createdTo,
    bool agenda = false,
  }) async {
    try {
      // Todas las páginas: el tablero no puede dejar prospectos fuera.
      final items = <LeadItem>[];
      for (var page = 1; ; page++) {
        final response = await _dio.get<dynamic>(
          '/api/crm/leads/',
          queryParameters: {
            'page': page,
            'page_size': 100,
            'ordering': '-created',
            // La agenda trae a todos los contactos; lo demás, solo prospectos.
            if (agenda) 'scope': 'agenda',
            if (status != null && status.isNotEmpty) 'status': status,
            if (search != null && search.isNotEmpty) 'search': search,
            if (sourceId != null && sourceId.isNotEmpty) 'source': sourceId,
            if (createdFrom != null) 'created_from': createdFrom,
            if (createdTo != null) 'created_to': createdTo,
          },
        );
        final data = response.data;
        final results = asResults(data);
        items.addAll(results.map(LeadItem.fromJson));
        if (results.isEmpty || data is! Map || data['next'] == null) break;
      }
      return items;
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Prospectos con requerimiento asignado a la persona que consulta.
  Future<List<LeadPendingItem>> myPending() async {
    try {
      final items = <LeadPendingItem>[];
      for (var page = 1; ; page++) {
        final response = await _dio.get<dynamic>(
          '/api/crm/leads/my_pending/',
          queryParameters: {'page': page, 'page_size': 100},
        );
        final data = response.data;
        final results = asResults(data);
        items.addAll(results.map(LeadPendingItem.fromJson));
        if (results.isEmpty || data is! Map || data['next'] == null) break;
      }
      return items;
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Embudo acumulado; `created_from`/`created_to` opcionales (YYYY-MM-DD).
  Future<LeadFunnel> leadFunnel({
    String? createdFrom,
    String? createdTo,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/crm/leads/funnel/',
        queryParameters: {
          if (createdFrom != null) 'created_from': createdFrom,
          if (createdTo != null) 'created_to': createdTo,
        },
      );
      return LeadFunnel.fromJson(response.data ?? const {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Eventos del calendario (máximo 62 días; `from` y `to` obligatorios).
  Future<List<LeadCalendarEvent>> calendarEvents({
    required String from,
    required String to,
    String? leadId,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        '/api/crm/leads/calendar/',
        queryParameters: {
          'from': from,
          'to': to,
          if (leadId != null) 'lead_id': leadId,
        },
      );
      return asResults(response.data).map(LeadCalendarEvent.fromJson).toList();
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Resumen de la semana (`days` = 7 o 30).
  Future<WeeklySummary> weeklySummary({int days = 7}) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/crm/leads/weekly_summary/',
        queryParameters: {'days': days},
      );
      return WeeklySummary.fromJson(response.data ?? const {}, days: days);
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Tiempo y esfuerzo del prospecto (sin costo monetario).
  Future<LeadPerformance> leadPerformance(String id) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/crm/leads/$id/performance/',
      );
      return LeadPerformance.fromJson(response.data ?? const {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<LeadItem> lead(String id) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/crm/leads/$id/',
      );
      return LeadItem.fromJson(response.data ?? {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<LeadRequirementPage> leadRequirements(
    String id, {
    int page = 1,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        '/api/crm/leads/$id/requirements/',
        queryParameters: {'page': page},
      );
      final data = response.data;
      return (
        items: asResults(data).map(LeadRequirementItem.fromJson).toList(),
        hasMore: data is Map && data['next'] != null,
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Plantilla Excel para importar prospectos.
  Future<List<int>> leadImportTemplate() async {
    try {
      final response = await _dio.get<List<int>>(
        '/api/crm/leads/import_template/',
        options: Options(responseType: ResponseType.bytes),
      );
      return response.data ?? const [];
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Valida (`dryRun`) o importa el archivo. Los duplicados se omiten.
  Future<LeadImportReport> importLeads({
    required String name,
    required List<int> bytes,
    required bool dryRun,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/crm/leads/import/',
        data: FormData.fromMap({
          'file': MultipartFile.fromBytes(bytes, filename: name),
          'dry_run': dryRun ? 'true' : 'false',
        }),
      );
      return LeadImportReport.fromJson(response.data ?? const {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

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
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/crm/leads/',
        data: {
          'first_name': firstName,
          'last_name': lastName ?? '',
          'email': email ?? '',
          'phone': phone ?? '',
          'company': company ?? '',
          if (jobTitleId != null && jobTitleId.isNotEmpty)
            'job_title': int.parse(jobTitleId),
          'notes': notes ?? '',
          'status': 'NEW',
          'score': score,
          if (region != null) 'region': region,
          if (commune != null) 'commune': commune,
          if (sourceId != null && sourceId.isNotEmpty) 'source': sourceId,
          ...?links?.toBody(),
        },
      );
      return LeadItem.fromJson(response.data ?? {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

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
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        '/api/crm/leads/$id/',
        data: {
          'first_name': firstName,
          if (priority != null) 'priority': priority,
          if (lastName != null) 'last_name': lastName,
          if (email != null) 'email': email,
          if (phone != null) 'phone': phone,
          if (company != null) 'company': company,
          if (jobTitleId != null) 'job_title': int.tryParse(jobTitleId),
          if (notes != null) 'notes': notes,
          if (region != null) 'region': region,
          if (commune != null) 'commune': commune,
          if (sourceId != null) 'source': sourceId.isEmpty ? null : sourceId,
          if (status != null) 'status': status,
          if (score != null) 'score': score,
          ...?links?.toBody(),
        },
      );
      return LeadItem.fromJson(response.data ?? {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> deleteLead(String id) async {
    try {
      await _dio.delete<dynamic>('/api/crm/leads/$id/');
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> setLeadStatus({
    required String id,
    required String status,
    String? noRequirementReason,
  }) async {
    try {
      await _dio.patch<dynamic>(
        '/api/crm/leads/$id/',
        data: {
          'status': status,
          if (noRequirementReason != null && noRequirementReason.isNotEmpty)
            'no_requirement_reason': noRequirementReason,
        },
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<LeadItem> convertLead(String id) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/crm/leads/$id/convert/',
      );
      return LeadItem.fromJson(response.data ?? {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<OpportunityStageItem>> stages() async {
    try {
      final response = await _dio.get<dynamic>(
        '/api/crm/opportunity-stages/',
        queryParameters: {'page_size': 100, 'ordering': 'order'},
      );
      return presentStages(
        asResults(response.data).map(OpportunityStageItem.fromJson).toList(),
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> createStage({
    required String name,
    required int order,
    required int probability,
    required String color,
    required bool isClosed,
    required bool isWon,
    bool isVisible = true,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/api/crm/opportunity-stages/',
        data: {
          'name': name,
          'order': order,
          'probability': probability,
          'color': color,
          'is_closed': isClosed,
          'is_won': isWon,
          'is_visible': isVisible,
        },
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> deleteStage(String id) async {
    try {
      await _dio.delete<dynamic>('/api/crm/opportunity-stages/$id/');
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> seedWaterStages() async {
    final existing = await stages();
    final names = {for (final s in existing) s.name.toLowerCase().trim()};
    for (var i = 0; i < defaultWaterStages.length; i++) {
      final stage = defaultWaterStages[i];
      if (names.contains(stage.name.toLowerCase())) continue;
      await createStage(
        name: stage.name,
        order: i + 1,
        probability: stage.probability,
        color: stage.color,
        isClosed: stage.closed,
        isWon: stage.won,
        isVisible: !hiddenStageNames.contains(stage.name),
      );
    }
  }

  Future<List<OpportunityItem>> opportunities({
    String? clientId,
    String? stageId,
    String? search,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        '/api/crm/opportunities/',
        queryParameters: {
          'page_size': 100,
          'ordering': '-created',
          if (clientId != null && clientId.isNotEmpty) 'client': clientId,
          if (stageId != null && stageId.isNotEmpty) 'stage': stageId,
          if (search != null && search.isNotEmpty) 'search': search,
        },
      );
      return asResults(response.data).map(OpportunityItem.fromJson).toList();
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<OpportunityItem> retrieve(String id) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/crm/opportunities/$id/',
      );
      return OpportunityItem.fromJson(response.data ?? {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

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
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/crm/opportunities/',
        data: {
          'title': title,
          'stage_id': stageId,
          'description': description ?? notes ?? '',
          'estimated_value': estimatedValue,
          if (actualValue > 0) 'actual_value': actualValue,
          if (clientId != null && clientId.isNotEmpty) 'client': clientId,
          if (leadId != null && leadId.isNotEmpty) 'lead': leadId,
          if (expectedCloseDate != null && expectedCloseDate.isNotEmpty)
            'expected_close_date': expectedCloseDate,
          ...?extras?.toBody(),
        },
      );
      return OpportunityItem.fromJson(response.data ?? {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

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
    try {
      final desc = description ?? notes;
      final response = await _dio.patch<Map<String, dynamic>>(
        '/api/crm/opportunities/$id/',
        data: {
          'title': title,
          if (stageId != null && stageId.isNotEmpty) 'stage_id': stageId,
          if (desc != null) 'description': desc,
          if (clientId != null) 'client': clientId.isEmpty ? null : clientId,
          if (estimatedValue != null) 'estimated_value': estimatedValue,
          if (actualValue != null) 'actual_value': actualValue,
          if (expectedCloseDate != null)
            'expected_close_date': expectedCloseDate.isEmpty
                ? null
                : expectedCloseDate,
          ...?extras?.toBody(),
        },
      );
      return OpportunityItem.fromJson(response.data ?? {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> deleteOpportunity(String id) async {
    try {
      await _dio.delete<dynamic>('/api/crm/opportunities/$id/');
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> move({
    required String id,
    required String stageId,
    String? lostReasonId,
    String? lostReasonText,
    String? overrideReason,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/api/crm/opportunities/$id/move/',
        data: {
          'stage_id': stageId,
          if (lostReasonId != null && lostReasonId.isNotEmpty)
            'lost_reason_id': lostReasonId,
          if (lostReasonText != null && lostReasonText.isNotEmpty)
            'lost_reason_text': lostReasonText,
          if (overrideReason != null && overrideReason.isNotEmpty)
            'override_reason': overrideReason,
        },
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<FollowUpCategoryItem>> followUpCategories() async {
    try {
      final response = await _dio.get<dynamic>(
        '/api/crm/follow-up-categories/',
        queryParameters: {'page_size': 100, 'ordering': 'order'},
      );
      return asResults(response.data)
          .map(FollowUpCategoryItem.fromJson)
          .toList();
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<FollowUpItem>> todayActivities() async {
    try {
      final response = await _dio.get<dynamic>(
        '/api/crm/opportunity-activities/',
        queryParameters: {'page_size': 100, 'ordering': 'scheduled_at'},
      );
      final today = DateTime.now();
      return [
        for (final item in asResults(response.data).map(FollowUpItem.fromJson))
          if (_isSameDay(item.scheduledAt, today) && !item.isCompleted) item,
      ];
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  bool _isSameDay(DateTime? when, DateTime today) {
    if (when == null) return false;
    final local = when.toLocal();
    return local.year == today.year &&
        local.month == today.month &&
        local.day == today.day;
  }

  Future<List<FollowUpItem>> activities(String opportunityId) async {
    try {
      final response = await _dio.get<dynamic>(
        '/api/crm/opportunity-activities/',
        queryParameters: {
          'opportunity': opportunityId,
          'page_size': 100,
          'ordering': '-created',
        },
      );
      return asResults(response.data).map(FollowUpItem.fromJson).toList();
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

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
    try {
      await _dio.post<dynamic>(
        '/api/crm/opportunity-activities/',
        data: {
          'opportunity': opportunityId,
          'activity_type': activityType,
          'description': description,
          'priority': priority,
          'status': status,
          if (assignedToId != null && assignedToId.isNotEmpty)
            'assigned_to': assignedToId,
          if (categoryId != null && categoryId.isNotEmpty)
            'category': categoryId,
          if (scheduledAt != null)
            'scheduled_at': scheduledAt.toUtc().toIso8601String(),
          if (endAt != null) 'end_at': endAt.toUtc().toIso8601String(),
          if (intakeOn != null && intakeOn.isNotEmpty) 'intake_on': intakeOn,
          if (siteVisitNeeded != null) 'site_visit_needed': siteVisitNeeded,
          if (installRequirements != null && installRequirements.isNotEmpty)
            'install_requirements': installRequirements,
        },
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> deleteActivity(String id) async {
    try {
      await _dio.delete<dynamic>('/api/crm/opportunity-activities/$id/');
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> completeActivity(String id, {String? note}) async {
    try {
      await _dio.post<dynamic>(
        '/api/crm/opportunity-activities/$id/complete/',
        data: {
          if (note != null && note.trim().isNotEmpty) 'completion_note': note,
        },
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Cambia columna, prioridad, responsable, fecha o descripción de una tarea.
  Future<void> updateActivity(String id, Map<String, Object?> patch) async {
    try {
      await _dio.patch<dynamic>(
        '/api/crm/opportunity-activities/$id/',
        data: patch,
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<TaskFileItem>> activityFiles(String id) async {
    try {
      final response = await _dio.get<dynamic>(
        '/api/crm/opportunity-activities/$id/files/',
      );
      return asResults(response.data).map(TaskFileItem.fromJson).toList();
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> uploadActivityFile(
    String id, {
    required String name,
    required List<int> bytes,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/api/crm/opportunity-activities/$id/files/',
        data: FormData.fromMap({
          'file': MultipartFile.fromBytes(bytes, filename: name),
        }),
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<int>> downloadActivityFile(String id, String fileId) async {
    try {
      final response = await _dio.get<List<int>>(
        '/api/crm/opportunity-activities/$id/files/$fileId/',
        options: Options(responseType: ResponseType.bytes),
      );
      return response.data ?? const [];
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> deleteActivityFile(String id, String fileId) async {
    try {
      await _dio.delete<dynamic>(
        '/api/crm/opportunity-activities/$id/files/$fileId/',
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Tipos de tarea: los base (con su valor si está configurado) y los propios.
  Future<List<TaskTypeItem>> taskTypes() async {
    try {
      final response = await _dio.get<dynamic>(
        '/api/crm/activity-type-values/',
        queryParameters: {'page_size': 200},
      );
      final rows = {
        for (final row in asResults(response.data))
          asString(row['activity_type']): row,
      };
      TaskTypeItem build(String key, String label, bool custom) {
        final row = rows[key];
        return TaskTypeItem(
          key: key,
          label: row == null || asString(row['label']).isEmpty
              ? label
              : asString(row['label']),
          custom: custom,
          rowId: asStringOrNull(row?['id']),
          value: double.tryParse('${row?['value'] ?? 0}') ?? 0,
          points: (row?['points'] as num?)?.toInt() ?? 0,
          color: asStringOrNull(row?['color']),
        );
      }

      return [
        for (final e in activityTypeLabels.entries)
          if (e.key != 'STAGE_CHANGE') build(e.key, e.value, false),
        for (final key in rows.keys)
          if (!activityTypeLabels.containsKey(key)) build(key, key, true),
      ];
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Crea o actualiza el valor/puntos de un tipo; con [label] y sin [key]
  /// crea un tipo propio.
  Future<void> saveTaskType({
    String? rowId,
    String? key,
    String? label,
    double value = 0,
    int points = 0,
  }) async {
    final data = {
      if (key != null && rowId == null) 'activity_type': key,
      if (label != null) 'label': label,
      'value': value.toStringAsFixed(2),
      'points': points,
    };
    try {
      if (rowId == null) {
        await _dio.post<dynamic>('/api/crm/activity-type-values/', data: data);
      } else {
        await _dio.patch<dynamic>(
          '/api/crm/activity-type-values/$rowId/',
          data: data,
        );
      }
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> deleteTaskType(String rowId) async {
    try {
      await _dio.delete<dynamic>('/api/crm/activity-type-values/$rowId/');
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<ProposalItem>> proposals(String opportunityId) async {
    try {
      final response = await _dio.get<dynamic>(
        '/api/crm/opportunity-products/',
        queryParameters: {'opportunity': opportunityId, 'page_size': 100},
      );
      return asResults(response.data).map(ProposalItem.fromJson).toList();
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> createProposal({
    required String opportunityId,
    String? productId,
    String? serviceId,
    double quantity = 1,
    double unitPrice = 0,
    double discount = 0,
    String? notes,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/api/crm/opportunity-products/',
        data: {
          'opportunity': opportunityId,
          if (productId != null && productId.isNotEmpty) 'product': productId,
          if (serviceId != null && serviceId.isNotEmpty) 'service': serviceId,
          'quantity': quantity,
          'unit_price': unitPrice,
          if (discount > 0) 'discount': discount,
          'notes': notes ?? '',
        },
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> deleteProposal(String id) async {
    try {
      await _dio.delete<dynamic>('/api/crm/opportunity-products/$id/');
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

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
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/crm/leads/$leadId/register_contact/',
        data: {
          'channel': channel,
          'outcome': outcome,
          if (priority != null) 'priority': priority,
          if (requirementText != null) 'requirement_text': requirementText,
          if (requirementDueDate != null)
            'requirement_due_date': _isoDate(requirementDueDate),
          if (requirementAssignedToId != null)
            'requirement_assigned_to_id': int.tryParse(requirementAssignedToId),
          if (reason != null) 'reason': reason,
        },
      );
      return LeadItem.fromJson(response.data ?? const {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Contactos del Google del usuario; los que ya son prospectos vienen marcados.
  Future<GoogleContactsPage> googleContacts({
    String query = '',
    String pageToken = '',
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/crm/leads/google_contacts/',
        queryParameters: {
          if (query.trim().isNotEmpty) 'q': query.trim(),
          if (pageToken.isNotEmpty) 'page_token': pageToken,
        },
      );
      return GoogleContactsPage.fromJson(response.data ?? const {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Crea un prospecto por contacto elegido; omite los que ya existen.
  Future<GoogleImportResult> importGoogleContacts(
    List<GoogleContactChoice> choices,
  ) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/crm/leads/import_google_contacts/',
        data: {
          'contacts': [for (final c in choices) c.toJson()],
        },
      );
      final data = response.data ?? const {};
      return GoogleImportResult(
        created: (data['created'] as List<dynamic>? ?? const []).length,
        skipped: (data['skipped'] as List<dynamic>? ?? const []).length,
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Cambia el tipo de varios contactos (p. ej. pasarlos a prospecto).
  /// Si están vinculados a Google, la etiqueta «Kilde - prospectos» sigue.
  Future<int> setRelation(List<String> leadIds, String relationType) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/crm/leads/set_relation/',
        data: {'lead_ids': leadIds, 'relation_type': relationType},
      );
      return asInt(response.data?['updated']);
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Marca contactos de Google como «no son prospectos».
  Future<void> dismissGoogleContacts(List<String> resourceNames) async {
    try {
      await _dio.post<dynamic>(
        '/api/crm/leads/dismiss_google_contacts/',
        data: {'resource_names': resourceNames},
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Devuelve a «nuevos» contactos que se habían descartado.
  Future<void> restoreGoogleContacts(List<String> resourceNames) async {
    try {
      await _dio.post<dynamic>(
        '/api/crm/leads/restore_google_contacts/',
        data: {'resource_names': resourceNames},
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Sincroniza en ambos sentidos los prospectos vinculados a Google.
  Future<GoogleSyncResult> syncGoogleContacts() async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/crm/leads/sync_google_contacts/',
      );
      return GoogleSyncResult.fromJson(response.data ?? const {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Copia el prospecto al Google Contactos del usuario.
  Future<void> pushLeadToGoogle(String leadId) async {
    try {
      await _dio.post<dynamic>('/api/crm/leads/$leadId/push_google/');
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<String> deriveToStrom(String opportunityId) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/crm/opportunities/$opportunityId/derive_to_strom/',
      );
      return asString(response.data?['project_id']);
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Resumen real de lo que se copia a Strøm. Lo arma el API, no el listado.
  Future<KildeHandoff> derivationPreview(String opportunityId) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/crm/opportunities/$opportunityId/derivation_preview/',
      );
      return KildeHandoff.fromJson(response.data ?? const {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<KildeIndicators> kildeIndicators() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/crm/kilde/indicators/',
      );
      return KildeIndicators.fromJson(response.data ?? const {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<KildeMember>> kildeTeam() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/crm/kilde/team/',
      );
      final members = response.data?['members'];
      if (members is! List) return const [];
      return [
        for (final row in members)
          if (row is Map) KildeMember.fromJson(Map<String, dynamic>.from(row)),
      ];
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<SalesRoute>> salesRoutes() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/crm/kilde/routes/',
      );
      final rows = response.data?['routes'];
      if (rows is! List) return const [];
      return [
        for (final row in rows)
          if (row is Map) SalesRoute.fromJson(Map<String, dynamic>.from(row)),
      ];
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Crea la ruta (sin [id]) o la reemplaza completa.
  Future<SalesRoute> saveSalesRoute(
    Map<String, dynamic> body, {
    String? id,
  }) async {
    try {
      final response = id == null
          ? await _dio.post<Map<String, dynamic>>(
              '/api/crm/kilde/routes/',
              data: body,
            )
          : await _dio.put<Map<String, dynamic>>(
              '/api/crm/kilde/routes/$id/',
              data: body,
            );
      return SalesRoute.fromJson(response.data ?? const {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> archiveSalesRoute(String id) async {
    try {
      await _dio.delete<void>('/api/crm/kilde/routes/$id/');
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<SalesRouteEnrollment>> opportunityRoutes(
    String opportunityId,
  ) => _enrollments('/api/crm/kilde/opportunities/$opportunityId/routes/');

  Future<List<SalesRouteEnrollment>> leadRoutes(String leadId) =>
      _enrollments('/api/crm/kilde/leads/$leadId/routes/');

  Future<List<SalesRouteEnrollment>> _enrollments(String path) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(path);
      final rows = response.data?['enrollments'];
      if (rows is! List) return const [];
      return [
        for (final row in rows)
          if (row is Map)
            SalesRouteEnrollment.fromJson(Map<String, dynamic>.from(row)),
      ];
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> enrollInRoute(String opportunityId, String routeId) =>
      _enroll('/api/crm/kilde/opportunities/$opportunityId/routes/', routeId);

  /// Aplica la ruta al prospecto (el vendedor ya vio y confirmó el plan).
  Future<void> enrollLeadInRoute(String leadId, String routeId) =>
      _enroll('/api/crm/kilde/leads/$leadId/routes/', routeId);

  Future<void> _enroll(String path, String routeId) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        path,
        data: {'route_id': routeId},
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Hace una acción de ruta. Reunión: `start`, `minutes`, `attendees`,
  /// `with_meet`; Keep: `title`, `body`, `local`; el resto: `result`.
  Future<SalesRouteRun> completeRouteRun(
    String runId,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/crm/kilde/route-runs/$runId/complete/',
        data: body,
      );
      return SalesRouteRun.fromJson(response.data ?? const {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> skipRouteRun(String runId, {String reason = ''}) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        '/api/crm/kilde/route-runs/$runId/skip/',
        data: {'reason': reason},
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Acciones de rutas que me tocan hoy o están atrasadas.
  Future<List<MyRouteRun>> myRouteRuns() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/crm/kilde/route-runs/mine/',
      );
      final rows = response.data?['runs'];
      if (rows is! List) return const [];
      return [
        for (final row in rows)
          if (row is Map) MyRouteRun.fromJson(Map<String, dynamic>.from(row)),
      ];
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Agenda una reunión en el Google Calendar del usuario (con Meet).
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
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/crm/kilde/meetings/',
        data: {
          'lead_id': ?leadId,
          'opportunity_id': ?opportunityId,
          'title': title,
          'start': start.toUtc().toIso8601String(),
          'minutes': minutes,
          'attendees': attendees,
          'with_meet': withMeet,
          'description': description,
          if (calendarId.isNotEmpty) 'calendar_id': calendarId,
        },
      );
      return MeetingResult.fromJson(response.data ?? const {});
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> stopRouteEnrollment(String enrollmentId) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        '/api/crm/kilde/route-enrollments/$enrollmentId/stop/',
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Envía desde la cuenta del usuario un correo de ruta ya revisado.
  Future<void> sendRouteEmail(
    String runId, {
    required String to,
    required String subject,
    required String body,
  }) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        '/api/crm/kilde/route-runs/$runId/send/',
        data: {'to': to, 'subject': subject, 'body': body},
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<KildeAccessRequest>> kildeAccessRequests() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/crm/kilde/access-requests/',
      );
      final rows = response.data?['requests'];
      if (rows is! List) return const [];
      return [
        for (final row in rows)
          if (row is Map)
            KildeAccessRequest.fromJson(Map<String, dynamic>.from(row)),
      ];
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Aprueba la solicitud con un rol Kilde (`KILDE_SALES_REP` o
  /// `KILDE_SALES_LEAD`): la API crea el usuario y su asignación.
  Future<void> approveAccessRequest(int id, String roleCode) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        '/api/crm/kilde/access-requests/$id/approve/',
        data: {'role_code': roleCode},
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> rejectAccessRequest(int id) async {
    try {
      await _dio.post<Map<String, dynamic>>(
        '/api/crm/kilde/access-requests/$id/reject/',
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<KildeEditGrant>> editGrants() async {
    try {
      final response = await _dio.get<dynamic>(
        '/api/crm/kilde/edit-grants/',
      );
      return asResults(response.data)
          .map(KildeEditGrant.fromJson)
          .where((grant) => grant.isActive)
          .toList();
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Permiso por persona (`ALL`) o por pareja (`USER`, con [targetUserId]).
  Future<void> createEditGrant({
    required String granteeId,
    required EditGrantScope scope,
    String? targetUserId,
    String? validUntil,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/api/crm/kilde/edit-grants/',
        data: {
          'grantee_id': granteeId,
          'scope': scope.code,
          if (targetUserId != null) 'target_user_id': targetUserId,
          if (validUntil != null && validUntil.isNotEmpty)
            'valid_until': validUntil,
        },
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> revokeEditGrant(String id) async {
    try {
      await _dio.delete<dynamic>('/api/crm/kilde/edit-grants/$id/');
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Deriva el caso desde su etapa actual. Con [reassign] el responsable pasa
  /// a ser [granteeId]; sin él solo recibe permiso de edición.
  Future<void> deriveCase(
    String opportunityId, {
    required String granteeId,
    required bool reassign,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/api/crm/opportunities/$opportunityId/derive_case/',
        data: {'grantee_id': granteeId, 'reassign': reassign},
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Marca si la etapa permite derivar casos.
  Future<void> setStageDerivation(String id, {required bool allows}) async {
    try {
      await _dio.patch<dynamic>(
        '/api/crm/opportunity-stages/$id/',
        data: {'allows_derivation': allows},
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<KildeRenewal>> kildeRenewals() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/crm/kilde/renewals/',
      );
      final rows = response.data?['contracts'];
      if (rows is! List) return const [];
      return [
        for (final row in rows)
          if (row is Map) KildeRenewal.fromJson(Map<String, dynamic>.from(row)),
      ];
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<String> openRenewal(String contractId) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/crm/kilde/renewals/$contractId/open_opportunity/',
      );
      return asString(response.data?['id']);
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<Map<String, dynamic>> client360(String clientId) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/api/crm/kilde/clients/$clientId/360/',
      );
      return response.data ?? const {};
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Vincula un levantamiento que ya existe (sin oportunidad) a la oportunidad.
  Future<void> linkLevantamiento({
    required String surveyId,
    required String opportunityId,
  }) async {
    try {
      await _dio.patch<dynamic>(
        '/api/surveys/surveys/$surveyId/',
        data: {'opportunity_id': opportunityId},
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<String> openLevantamiento({
    required String opportunityId,
    required String title,
    String? quoteResponseOn,
    String? openQuestions,
    String? resolutionMeetingOn,
    bool? resolutionMeetingDone,
    String? plantId,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/surveys/surveys/',
        data: {
          'title': title,
          'survey_type': 'CUSTOM',
          'status': 'ACTIVE',
          'opportunity_id': opportunityId,
          if (plantId != null) 'plant': plantId,
          if (quoteResponseOn != null) 'quote_response_on': quoteResponseOn,
          if (openQuestions != null) 'open_questions': openQuestions,
          if (resolutionMeetingOn != null)
            'resolution_meeting_on': resolutionMeetingOn,
          if (resolutionMeetingDone != null)
            'resolution_meeting_done': resolutionMeetingDone,
        },
      );
      return asString(response.data?['id']);
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> uploadClientPoFile({
    required String quotationId,
    required List<int> bytes,
    required String filename,
  }) async {
    try {
      await _dio.patch<dynamic>(
        '/api/sales/quotations/$quotationId/',
        data: FormData.fromMap({
          'client_po_file': MultipartFile.fromBytes(bytes, filename: filename),
        }),
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<KildeRfi>> rfis() async {
    try {
      final response = await _dio.get<dynamic>(
        '/api/crm/rfis/',
        queryParameters: {'page_size': 100, 'ordering': '-created'},
      );
      return asResults(response.data).map(KildeRfi.fromJson).toList();
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> createRfi({
    required String question,
    required bool blocking,
    String? clientId,
    String? opportunityId,
    String? quotationId,
  }) async {
    try {
      final client = int.tryParse(clientId ?? '');
      await _dio.post<dynamic>(
        '/api/crm/rfis/',
        data: {
          'question': question,
          'is_blocking': blocking,
          if (client != null) 'client': client,
          if (opportunityId != null && opportunityId.isNotEmpty)
            'opportunity': opportunityId,
          if (quotationId != null && quotationId.isNotEmpty)
            'quotation': quotationId,
        },
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> answerRfi({required String id, required String answer}) async {
    try {
      await _dio.post<dynamic>(
        '/api/crm/rfis/$id/answer/',
        data: {'answer': answer},
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> assignRfi({required String id, required String userId}) async {
    try {
      await _dio.post<dynamic>(
        '/api/crm/rfis/$id/assign/',
        data: {'assigned_to': int.tryParse(userId) ?? userId},
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> closeRfi(String id) async {
    try {
      await _dio.post<dynamic>('/api/crm/rfis/$id/close/');
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> reopenRfi({required String id, required String reason}) async {
    try {
      await _dio.post<dynamic>(
        '/api/crm/rfis/$id/reopen/',
        data: {'reason': reason},
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<KildeQuote>> quotations({String? opportunityId}) async {
    try {
      final scoped = opportunityId != null && opportunityId.isNotEmpty;
      final response = await _dio.get<dynamic>(
        '/api/sales/quotations/',
        queryParameters: {
          'page_size': scoped ? 100 : 50,
          'ordering': scoped ? '-version' : '-created',
          if (scoped) 'opportunity': opportunityId,
        },
      );
      return asResults(response.data).map(KildeQuote.fromJson).toList();
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> saveQuotationVersion({
    required String id,
    required String validUntil,
    required double total,
    List<Map<String, dynamic>>? items,
  }) async {
    try {
      final canSendItems =
          items != null &&
          items.isNotEmpty &&
          items.every((row) => row['product'] != null);
      await _dio.patch<dynamic>(
        '/api/sales/quotations/$id/',
        data: {
          if (validUntil.isNotEmpty) 'valid_until': validUntil,
          'total_amount': total,
          if (canSendItems) 'items': items,
        },
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<int>> clientPoFile(String quotationId) async {
    try {
      final response = await _dio.get<List<int>>(
        '/api/sales/quotations/$quotationId/client-po-file/',
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw const ApiError(message: 'El archivo de la OC vino vacío.');
      }
      return bytes;
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> quoteAction(
    String id,
    String action, [
    Map<String, dynamic>? body,
  ]) async {
    try {
      await _dio.post<dynamic>(
        '/api/sales/quotations/$id/$action/',
        data: body ?? const <String, dynamic>{},
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<KildeQuote> quotation(String id) async {
    try {
      final response = await _dio.get<dynamic>('/api/sales/quotations/$id/');
      return KildeQuote.fromJson(_quoteMap(response.data));
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<QuoteVersion>> quotationVersions(String id) async {
    try {
      final response = await _dio.get<dynamic>(
        '/api/sales/quotations/$id/versions/',
      );
      final versions =
          asResults(response.data).map(QuoteVersion.fromJson).toList()
            ..sort((a, b) => a.version.compareTo(b.version));
      return versions;
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> registerClientPo({
    required String quotationId,
    required String number,
    required String receivedOn,
    required String netAmount,
    List<int>? fileBytes,
    String? filename,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/api/sales/quotations/$quotationId/register_client_po/',
        data: FormData.fromMap({
          'client_po_number': number,
          'client_po_received_on': receivedOn,
          'client_po_net_amount': netAmount,
          if (fileBytes != null && (filename ?? '').isNotEmpty)
            'client_po_file': MultipartFile.fromBytes(
              fileBytes,
              filename: filename,
            ),
        }),
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> uploadQuotationResource({
    required String quotationId,
    required String name,
    required List<int> bytes,
    required String filename,
    String? description,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/api/sales/order-resources/',
        data: FormData.fromMap({
          'name': name,
          'order': quotationId,
          'file': MultipartFile.fromBytes(bytes, filename: filename),
          if ((description ?? '').isNotEmpty) 'description': description,
        }),
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<KildeQuote> createQuotation(QuoteDraft draft) async {
    try {
      final clientId = int.tryParse(draft.clientId);
      final productId = int.tryParse(draft.productId ?? '');
      final response = await _dio.post<dynamic>(
        '/api/sales/quotations/',
        data: {
          'date': kildeSantiagoDate(),
          if (clientId != null) 'client_id': clientId,
          'observation': draft.glosa,
          if ((draft.validUntil ?? '').isNotEmpty)
            'valid_until': draft.validUntil,
          if ((draft.opportunityId ?? '').isNotEmpty)
            'opportunity_id': draft.opportunityId,
          if ((draft.businessLineId ?? '').isNotEmpty)
            'business_line': draft.businessLineId,
          if ((draft.surveyId ?? '').isNotEmpty) 'survey_id': draft.surveyId,
          'order_type': 'SALE',
          'status': 'DRAFT',
          if (productId != null)
            'items': [
              {
                'product': productId,
                'quantity': draft.quantity.round().clamp(1, 1000000),
                'unit_price': draft.unitPrice,
                'notes': draft.glosa,
                if (draft.discount > 0) 'discount_percentage': draft.discount,
              },
            ],
        },
      );
      return KildeQuote.fromJson(_quoteMap(response.data));
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<List<int>> quotationPdf(String id) async {
    try {
      final response = await _dio.get<List<int>>(
        '/api/sales/quotations/$id/generate-pdf/',
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw const ApiError(message: 'El PDF de la cotización vino vacío.');
      }
      return bytes;
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Sube el PDF de Nubox y devuelve lo que leyó el parser. No guarda nada.
  Future<NuboxPreview> nuboxPreview(NuboxPdf file) async {
    try {
      final response = await _dio.post<dynamic>(
        '/api/sales/quotations/import-nubox/preview/',
        data: FormData.fromMap({
          'file': MultipartFile.fromBytes(file.bytes, filename: file.name),
        }),
      );
      return NuboxPreview.fromJson(_quoteMap(response.data));
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// Crea la cotización con los datos revisados y el mismo PDF adjunto.
  Future<KildeQuote> importNubox({
    required NuboxPdf file,
    required NuboxImportDraft draft,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        '/api/sales/quotations/import-nubox/',
        data: FormData.fromMap({
          'file': MultipartFile.fromBytes(file.bytes, filename: file.name),
          'payload': jsonEncode(draft.toPayload()),
        }),
      );
      return KildeQuote.fromJson(_quoteMap(response.data));
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  /// PDF de Nubox adjunto a la cotización importada.
  Future<List<int>> externalPdf(String id) async {
    try {
      final response = await _dio.get<List<int>>(
        '/api/sales/quotations/$id/external-pdf/',
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw const ApiError(message: 'El PDF de Nubox vino vacío.');
      }
      return bytes;
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Map<String, dynamic> _quoteMap(Object? data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const ApiError(
      message: 'La cotización no volvió en el formato esperado.',
    );
  }

  Future<List<LostReasonItem>> lostReasons() async {
    try {
      final response = await _dio.get<dynamic>(
        '/api/crm/lost-reasons/',
        queryParameters: {'page_size': 100, 'ordering': 'name'},
      );
      return asResults(response.data).map(LostReasonItem.fromJson).toList();
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }

  Future<void> createLostReason(String name) async {
    try {
      await _dio.post<dynamic>(
        '/api/crm/lost-reasons/',
        data: {'name': name},
      );
    } on Object catch (error, stack) {
      _rethrow(error, stack);
    }
  }
}

/// Fecha en formato `yyyy-MM-dd` que espera el API.
String _isoDate(DateTime day) {
  final m = day.month.toString().padLeft(2, '0');
  final d = day.day.toString().padLeft(2, '0');
  return '${day.year}-$m-$d';
}
