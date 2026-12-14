import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/features/crm/data/lead_company_repository.dart';

final leadCompanyRepositoryProvider = Provider<LeadCompanyRepository>((ref) {
  if (ref.watch(dataModeProvider) == NereusDataMode.fixture) {
    return FixtureLeadCompanyRepository(ref.watch(fixtureStoreProvider));
  }
  return LeadCompanyRepository(
    dio: ref.watch(dioProvider),
    session: ref.watch(sessionControllerProvider),
  );
});
