import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/polling/foreground_poll.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/features/crm/data/fixture_crm_repository.dart';
import 'package:nereus_app/features/crm/data/fixture_lead_records_repository.dart';
import 'package:nereus_app/features/crm/data/lead_records_repository.dart';
import 'package:nereus_app/features/crm/domain/lead_records.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

final leadRecordsRepositoryProvider = Provider<LeadRecordsRepository>((ref) {
  final crm = ref.watch(crmRepositoryProvider);
  if (crm is FixtureCrmRepository) return FixtureLeadRecordsRepository(crm);
  return LeadRecordsRepository(dio: ref.watch(dioProvider));
});

final leadNotesProvider = FutureProvider.autoDispose
    .family<List<LeadNoteItem>, String>((ref, leadId) {
      return ref.watch(leadRecordsRepositoryProvider).notes(leadId);
    }, retry: nereusNoRetry);

final leadFilesProvider = FutureProvider.autoDispose
    .family<List<LeadFileItem>, LeadFileParent>((ref, parent) {
      return ref.watch(leadRecordsRepositoryProvider).files(parent);
    }, retry: nereusNoRetry);

typedef LeadFileQuery = ({String q, String tag, String? leadId, int page});

final leadFileSearchProvider = FutureProvider.autoDispose
    .family<LeadFilePage, LeadFileQuery>((ref, query) {
      return ref
          .watch(leadRecordsRepositoryProvider)
          .searchFiles(
            q: query.q,
            tag: query.tag,
            leadId: query.leadId,
            page: query.page,
          );
    }, retry: nereusNoRetry);

final leadFileTagsProvider = FutureProvider.autoDispose<List<LeadTagCount>>(
  (ref) => ref.watch(leadRecordsRepositoryProvider).fileTags(),
  retry: nereusNoRetry,
);

final leadRegionsProvider = FutureProvider.autoDispose
    .family<List<RegionSummary>, LeadCreatedRange>((ref, range) {
      return ref
          .watch(leadRecordsRepositoryProvider)
          .byRegion(from: range.from, to: range.to);
    }, retry: nereusNoRetry);
