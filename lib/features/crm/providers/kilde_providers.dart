import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/polling/foreground_poll.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/kilde_edit_grant.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

final kildeIndicatorsProvider = FutureProvider<KildeIndicators>((ref) {
  return ref.watch(crmRepositoryProvider).kildeIndicators();
}, retry: nereusNoRetry);

final kildeTeamProvider = FutureProvider<List<KildeMember>>((ref) {
  return ref.watch(crmRepositoryProvider).kildeTeam();
}, retry: nereusNoRetry);

final kildeAccessRequestsProvider = FutureProvider<List<KildeAccessRequest>>((
  ref,
) {
  return ref.watch(crmRepositoryProvider).kildeAccessRequests();
}, retry: nereusNoRetry);

final todayActivitiesProvider = FutureProvider<List<FollowUpItem>>((ref) {
  return ref.watch(crmRepositoryProvider).todayActivities();
}, retry: nereusNoRetry);

final kildeRenewalsProvider = FutureProvider<List<KildeRenewal>>((ref) {
  return ref.watch(crmRepositoryProvider).kildeRenewals();
}, retry: nereusNoRetry);

final kildeRfisProvider = FutureProvider<List<KildeRfi>>((ref) {
  return ref.watch(crmRepositoryProvider).rfis();
}, retry: nereusNoRetry);

final kildeQuotesProvider = FutureProvider<List<KildeQuote>>((ref) {
  return ref.watch(crmRepositoryProvider).quotations();
}, retry: nereusNoRetry);

final opportunityQuotesProvider =
    FutureProvider.family<List<KildeQuote>, String>((ref, opportunityId) {
      return ref
          .watch(crmRepositoryProvider)
          .quotations(
            opportunityId: opportunityId,
          );
    }, retry: nereusNoRetry);

final lostReasonsProvider = FutureProvider<List<LostReasonItem>>((ref) {
  return ref.watch(crmRepositoryProvider).lostReasons();
}, retry: nereusNoRetry);

final kildeEditGrantsProvider = FutureProvider<List<KildeEditGrant>>((ref) {
  return ref.watch(crmRepositoryProvider).editGrants();
}, retry: nereusNoRetry);
