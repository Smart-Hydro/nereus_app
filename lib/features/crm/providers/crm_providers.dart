import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/polling/foreground_poll.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/features/crm/data/crm_repository.dart';
import 'package:nereus_app/features/crm/data/fixture_crm_repository.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_calendar.dart';
import 'package:nereus_app/features/crm/domain/lead_funnel.dart';
import 'package:nereus_app/features/crm/domain/lead_performance.dart';
import 'package:nereus_app/features/crm/domain/lead_pending.dart';
import 'package:nereus_app/features/crm/domain/weekly_summary.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'crm_providers.g.dart';

@Riverpod(keepAlive: true, retry: nereusNoRetry)
CrmRepository crmRepository(Ref ref) {
  if (ref.watch(dataModeProvider) == NereusDataMode.fixture) {
    return FixtureCrmRepository(store: ref.watch(fixtureStoreProvider));
  }
  return CrmRepository(dio: ref.watch(dioProvider));
}

@Riverpod(retry: nereusNoRetry)
Future<CrmDashboardSummary> crmSummary(Ref ref) {
  return ref.watch(crmRepositoryProvider).summary();
}

@Riverpod(retry: nereusNoRetry)
Future<List<LeadSourceItem>> leadSources(Ref ref) {
  return ref.watch(crmRepositoryProvider).leadSources();
}

@Riverpod(retry: nereusNoRetry)
Future<List<FollowUpCategoryItem>> followUpCategories(Ref ref) {
  return ref.watch(crmRepositoryProvider).followUpCategories();
}

/// Rango `YYYY-MM-DD` de creación (nulo = sin límite).
typedef LeadCreatedRange = ({String? from, String? to});

@Riverpod(retry: nereusNoRetry)
Future<List<LeadItem>> leads(Ref ref, LeadCreatedRange range) {
  return ref
      .watch(crmRepositoryProvider)
      .leads(createdFrom: range.from, createdTo: range.to);
}

@Riverpod(retry: nereusNoRetry)
Future<List<LeadPendingItem>> myPending(Ref ref) {
  return ref.watch(crmRepositoryProvider).myPending();
}

@Riverpod(retry: nereusNoRetry)
Future<WeeklySummary> weeklySummary(Ref ref, int days) {
  return ref.watch(crmRepositoryProvider).weeklySummary(days: days);
}

@Riverpod(retry: nereusNoRetry)
Future<LeadFunnel> leadFunnel(Ref ref, LeadCreatedRange range) {
  return ref
      .watch(crmRepositoryProvider)
      .leadFunnel(createdFrom: range.from, createdTo: range.to);
}

/// Rango `from`/`to` en YYYY-MM-DD, más prospecto opcional.
typedef LeadCalendarQuery = ({String from, String to, String? leadId});

@Riverpod(retry: nereusNoRetry)
Future<List<LeadCalendarEvent>> calendarEvents(
  Ref ref,
  LeadCalendarQuery query,
) {
  return ref
      .watch(crmRepositoryProvider)
      .calendarEvents(
        from: query.from,
        to: query.to,
        leadId: query.leadId,
      );
}

@Riverpod(retry: nereusNoRetry)
Future<LeadPerformance> leadPerformance(Ref ref, String leadId) {
  return ref.watch(crmRepositoryProvider).leadPerformance(leadId);
}

@Riverpod(retry: nereusNoRetry)
Future<List<OpportunityStageItem>> opportunityStages(Ref ref) {
  return ref.watch(crmRepositoryProvider).stages();
}

@Riverpod(retry: nereusNoRetry)
Future<List<OpportunityItem>> opportunities(Ref ref, {String? clientId}) {
  return ref.watch(crmRepositoryProvider).opportunities(clientId: clientId);
}

@Riverpod(retry: nereusNoRetry)
Future<OpportunityItem> opportunityDetail(Ref ref, String id) {
  return ref.watch(crmRepositoryProvider).retrieve(id);
}

@Riverpod(retry: nereusNoRetry)
Future<List<FollowUpItem>> opportunityActivities(Ref ref, String id) {
  return ref.watch(crmRepositoryProvider).activities(id);
}

@Riverpod(retry: nereusNoRetry)
Future<List<ProposalItem>> opportunityProposals(Ref ref, String id) {
  return ref.watch(crmRepositoryProvider).proposals(id);
}
