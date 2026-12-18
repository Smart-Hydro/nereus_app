// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'crm_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(crmRepository)
const crmRepositoryProvider = CrmRepositoryProvider._();

final class CrmRepositoryProvider
    extends $FunctionalProvider<CrmRepository, CrmRepository, CrmRepository>
    with $Provider<CrmRepository> {
  const CrmRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: nereusNoRetry,
        name: r'crmRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$crmRepositoryHash();

  @$internal
  @override
  $ProviderElement<CrmRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  CrmRepository create(Ref ref) {
    return crmRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CrmRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CrmRepository>(value),
    );
  }
}

String _$crmRepositoryHash() => r'19f5ad911f6dc104f52596d4a865edad08032e0d';

@ProviderFor(crmSummary)
const crmSummaryProvider = CrmSummaryProvider._();

final class CrmSummaryProvider
    extends
        $FunctionalProvider<
          AsyncValue<CrmDashboardSummary>,
          CrmDashboardSummary,
          FutureOr<CrmDashboardSummary>
        >
    with
        $FutureModifier<CrmDashboardSummary>,
        $FutureProvider<CrmDashboardSummary> {
  const CrmSummaryProvider._()
    : super(
        from: null,
        argument: null,
        retry: nereusNoRetry,
        name: r'crmSummaryProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$crmSummaryHash();

  @$internal
  @override
  $FutureProviderElement<CrmDashboardSummary> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<CrmDashboardSummary> create(Ref ref) {
    return crmSummary(ref);
  }
}

String _$crmSummaryHash() => r'f7fef1664b18ff7289adc51b92d2e307fb045125';

@ProviderFor(leadSources)
const leadSourcesProvider = LeadSourcesProvider._();

final class LeadSourcesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<LeadSourceItem>>,
          List<LeadSourceItem>,
          FutureOr<List<LeadSourceItem>>
        >
    with
        $FutureModifier<List<LeadSourceItem>>,
        $FutureProvider<List<LeadSourceItem>> {
  const LeadSourcesProvider._()
    : super(
        from: null,
        argument: null,
        retry: nereusNoRetry,
        name: r'leadSourcesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$leadSourcesHash();

  @$internal
  @override
  $FutureProviderElement<List<LeadSourceItem>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<LeadSourceItem>> create(Ref ref) {
    return leadSources(ref);
  }
}

String _$leadSourcesHash() => r'd836b700a177dc359ba478e780bdd9227c126dd5';

@ProviderFor(followUpCategories)
const followUpCategoriesProvider = FollowUpCategoriesProvider._();

final class FollowUpCategoriesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<FollowUpCategoryItem>>,
          List<FollowUpCategoryItem>,
          FutureOr<List<FollowUpCategoryItem>>
        >
    with
        $FutureModifier<List<FollowUpCategoryItem>>,
        $FutureProvider<List<FollowUpCategoryItem>> {
  const FollowUpCategoriesProvider._()
    : super(
        from: null,
        argument: null,
        retry: nereusNoRetry,
        name: r'followUpCategoriesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$followUpCategoriesHash();

  @$internal
  @override
  $FutureProviderElement<List<FollowUpCategoryItem>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<FollowUpCategoryItem>> create(Ref ref) {
    return followUpCategories(ref);
  }
}

String _$followUpCategoriesHash() =>
    r'0732fa0d901ef9cecf984944f32248ef4520405e';

@ProviderFor(leads)
const leadsProvider = LeadsFamily._();

final class LeadsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<LeadItem>>,
          List<LeadItem>,
          FutureOr<List<LeadItem>>
        >
    with $FutureModifier<List<LeadItem>>, $FutureProvider<List<LeadItem>> {
  const LeadsProvider._({
    required LeadsFamily super.from,
    required LeadCreatedRange super.argument,
  }) : super(
         retry: nereusNoRetry,
         name: r'leadsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$leadsHash();

  @override
  String toString() {
    return r'leadsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<LeadItem>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<LeadItem>> create(Ref ref) {
    final argument = this.argument as LeadCreatedRange;
    return leads(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is LeadsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$leadsHash() => r'9b6a2750cb1ad12eb331bcc37edf3423eb825368';

final class LeadsFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<LeadItem>>, LeadCreatedRange> {
  const LeadsFamily._()
    : super(
        retry: nereusNoRetry,
        name: r'leadsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  LeadsProvider call(LeadCreatedRange range) =>
      LeadsProvider._(argument: range, from: this);

  @override
  String toString() => r'leadsProvider';
}

@ProviderFor(myPending)
const myPendingProvider = MyPendingProvider._();

final class MyPendingProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<LeadPendingItem>>,
          List<LeadPendingItem>,
          FutureOr<List<LeadPendingItem>>
        >
    with
        $FutureModifier<List<LeadPendingItem>>,
        $FutureProvider<List<LeadPendingItem>> {
  const MyPendingProvider._()
    : super(
        from: null,
        argument: null,
        retry: nereusNoRetry,
        name: r'myPendingProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$myPendingHash();

  @$internal
  @override
  $FutureProviderElement<List<LeadPendingItem>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<LeadPendingItem>> create(Ref ref) {
    return myPending(ref);
  }
}

String _$myPendingHash() => r'b4d70bc034c1dd87be8ca4b92a0bdf8059da8e51';

@ProviderFor(weeklySummary)
const weeklySummaryProvider = WeeklySummaryFamily._();

final class WeeklySummaryProvider
    extends
        $FunctionalProvider<
          AsyncValue<WeeklySummary>,
          WeeklySummary,
          FutureOr<WeeklySummary>
        >
    with $FutureModifier<WeeklySummary>, $FutureProvider<WeeklySummary> {
  const WeeklySummaryProvider._({
    required WeeklySummaryFamily super.from,
    required int super.argument,
  }) : super(
         retry: nereusNoRetry,
         name: r'weeklySummaryProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$weeklySummaryHash();

  @override
  String toString() {
    return r'weeklySummaryProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<WeeklySummary> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<WeeklySummary> create(Ref ref) {
    final argument = this.argument as int;
    return weeklySummary(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is WeeklySummaryProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$weeklySummaryHash() => r'bd82b3001fa0084374bd91253bcbf40c5c758d8e';

final class WeeklySummaryFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<WeeklySummary>, int> {
  const WeeklySummaryFamily._()
    : super(
        retry: nereusNoRetry,
        name: r'weeklySummaryProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  WeeklySummaryProvider call(int days) =>
      WeeklySummaryProvider._(argument: days, from: this);

  @override
  String toString() => r'weeklySummaryProvider';
}

@ProviderFor(leadFunnel)
const leadFunnelProvider = LeadFunnelFamily._();

final class LeadFunnelProvider
    extends
        $FunctionalProvider<
          AsyncValue<LeadFunnel>,
          LeadFunnel,
          FutureOr<LeadFunnel>
        >
    with $FutureModifier<LeadFunnel>, $FutureProvider<LeadFunnel> {
  const LeadFunnelProvider._({
    required LeadFunnelFamily super.from,
    required LeadCreatedRange super.argument,
  }) : super(
         retry: nereusNoRetry,
         name: r'leadFunnelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$leadFunnelHash();

  @override
  String toString() {
    return r'leadFunnelProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<LeadFunnel> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<LeadFunnel> create(Ref ref) {
    final argument = this.argument as LeadCreatedRange;
    return leadFunnel(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is LeadFunnelProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$leadFunnelHash() => r'14d28b6fc0e69596ce9b9f6876fb49b84a6931dc';

final class LeadFunnelFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<LeadFunnel>, LeadCreatedRange> {
  const LeadFunnelFamily._()
    : super(
        retry: nereusNoRetry,
        name: r'leadFunnelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  LeadFunnelProvider call(LeadCreatedRange range) =>
      LeadFunnelProvider._(argument: range, from: this);

  @override
  String toString() => r'leadFunnelProvider';
}

@ProviderFor(calendarEvents)
const calendarEventsProvider = CalendarEventsFamily._();

final class CalendarEventsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<LeadCalendarEvent>>,
          List<LeadCalendarEvent>,
          FutureOr<List<LeadCalendarEvent>>
        >
    with
        $FutureModifier<List<LeadCalendarEvent>>,
        $FutureProvider<List<LeadCalendarEvent>> {
  const CalendarEventsProvider._({
    required CalendarEventsFamily super.from,
    required LeadCalendarQuery super.argument,
  }) : super(
         retry: nereusNoRetry,
         name: r'calendarEventsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$calendarEventsHash();

  @override
  String toString() {
    return r'calendarEventsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<LeadCalendarEvent>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<LeadCalendarEvent>> create(Ref ref) {
    final argument = this.argument as LeadCalendarQuery;
    return calendarEvents(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is CalendarEventsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$calendarEventsHash() => r'1d47a14d518a46254671db638b2a767e4c5aa85f';

final class CalendarEventsFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<List<LeadCalendarEvent>>,
          LeadCalendarQuery
        > {
  const CalendarEventsFamily._()
    : super(
        retry: nereusNoRetry,
        name: r'calendarEventsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  CalendarEventsProvider call(LeadCalendarQuery query) =>
      CalendarEventsProvider._(argument: query, from: this);

  @override
  String toString() => r'calendarEventsProvider';
}

@ProviderFor(leadPerformance)
const leadPerformanceProvider = LeadPerformanceFamily._();

final class LeadPerformanceProvider
    extends
        $FunctionalProvider<
          AsyncValue<LeadPerformance>,
          LeadPerformance,
          FutureOr<LeadPerformance>
        >
    with $FutureModifier<LeadPerformance>, $FutureProvider<LeadPerformance> {
  const LeadPerformanceProvider._({
    required LeadPerformanceFamily super.from,
    required String super.argument,
  }) : super(
         retry: nereusNoRetry,
         name: r'leadPerformanceProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$leadPerformanceHash();

  @override
  String toString() {
    return r'leadPerformanceProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<LeadPerformance> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<LeadPerformance> create(Ref ref) {
    final argument = this.argument as String;
    return leadPerformance(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is LeadPerformanceProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$leadPerformanceHash() => r'624ff06e79ad10054091aabb77c9083b133159f2';

final class LeadPerformanceFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<LeadPerformance>, String> {
  const LeadPerformanceFamily._()
    : super(
        retry: nereusNoRetry,
        name: r'leadPerformanceProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  LeadPerformanceProvider call(String leadId) =>
      LeadPerformanceProvider._(argument: leadId, from: this);

  @override
  String toString() => r'leadPerformanceProvider';
}

@ProviderFor(opportunityStages)
const opportunityStagesProvider = OpportunityStagesProvider._();

final class OpportunityStagesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<OpportunityStageItem>>,
          List<OpportunityStageItem>,
          FutureOr<List<OpportunityStageItem>>
        >
    with
        $FutureModifier<List<OpportunityStageItem>>,
        $FutureProvider<List<OpportunityStageItem>> {
  const OpportunityStagesProvider._()
    : super(
        from: null,
        argument: null,
        retry: nereusNoRetry,
        name: r'opportunityStagesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$opportunityStagesHash();

  @$internal
  @override
  $FutureProviderElement<List<OpportunityStageItem>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<OpportunityStageItem>> create(Ref ref) {
    return opportunityStages(ref);
  }
}

String _$opportunityStagesHash() => r'8cb1d3eb9a195c4adee8ae2fb4a37fba301f8010';

@ProviderFor(opportunities)
const opportunitiesProvider = OpportunitiesFamily._();

final class OpportunitiesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<OpportunityItem>>,
          List<OpportunityItem>,
          FutureOr<List<OpportunityItem>>
        >
    with
        $FutureModifier<List<OpportunityItem>>,
        $FutureProvider<List<OpportunityItem>> {
  const OpportunitiesProvider._({
    required OpportunitiesFamily super.from,
    required String? super.argument,
  }) : super(
         retry: nereusNoRetry,
         name: r'opportunitiesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$opportunitiesHash();

  @override
  String toString() {
    return r'opportunitiesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<OpportunityItem>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<OpportunityItem>> create(Ref ref) {
    final argument = this.argument as String?;
    return opportunities(ref, clientId: argument);
  }

  @override
  bool operator ==(Object other) {
    return other is OpportunitiesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$opportunitiesHash() => r'88244defff8f04ff6c467cf0cd9736474eb3153d';

final class OpportunitiesFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<OpportunityItem>>, String?> {
  const OpportunitiesFamily._()
    : super(
        retry: nereusNoRetry,
        name: r'opportunitiesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  OpportunitiesProvider call({String? clientId}) =>
      OpportunitiesProvider._(argument: clientId, from: this);

  @override
  String toString() => r'opportunitiesProvider';
}

@ProviderFor(opportunityDetail)
const opportunityDetailProvider = OpportunityDetailFamily._();

final class OpportunityDetailProvider
    extends
        $FunctionalProvider<
          AsyncValue<OpportunityItem>,
          OpportunityItem,
          FutureOr<OpportunityItem>
        >
    with $FutureModifier<OpportunityItem>, $FutureProvider<OpportunityItem> {
  const OpportunityDetailProvider._({
    required OpportunityDetailFamily super.from,
    required String super.argument,
  }) : super(
         retry: nereusNoRetry,
         name: r'opportunityDetailProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$opportunityDetailHash();

  @override
  String toString() {
    return r'opportunityDetailProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<OpportunityItem> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<OpportunityItem> create(Ref ref) {
    final argument = this.argument as String;
    return opportunityDetail(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is OpportunityDetailProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$opportunityDetailHash() => r'bf387103da7a4d9e3de67a41dd82d959088fbe15';

final class OpportunityDetailFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<OpportunityItem>, String> {
  const OpportunityDetailFamily._()
    : super(
        retry: nereusNoRetry,
        name: r'opportunityDetailProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  OpportunityDetailProvider call(String id) =>
      OpportunityDetailProvider._(argument: id, from: this);

  @override
  String toString() => r'opportunityDetailProvider';
}

@ProviderFor(opportunityActivities)
const opportunityActivitiesProvider = OpportunityActivitiesFamily._();

final class OpportunityActivitiesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<FollowUpItem>>,
          List<FollowUpItem>,
          FutureOr<List<FollowUpItem>>
        >
    with
        $FutureModifier<List<FollowUpItem>>,
        $FutureProvider<List<FollowUpItem>> {
  const OpportunityActivitiesProvider._({
    required OpportunityActivitiesFamily super.from,
    required String super.argument,
  }) : super(
         retry: nereusNoRetry,
         name: r'opportunityActivitiesProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$opportunityActivitiesHash();

  @override
  String toString() {
    return r'opportunityActivitiesProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<FollowUpItem>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<FollowUpItem>> create(Ref ref) {
    final argument = this.argument as String;
    return opportunityActivities(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is OpportunityActivitiesProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$opportunityActivitiesHash() =>
    r'200e5a0f63d2e1a8923cedb8fa2c1a040f66b366';

final class OpportunityActivitiesFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<FollowUpItem>>, String> {
  const OpportunityActivitiesFamily._()
    : super(
        retry: nereusNoRetry,
        name: r'opportunityActivitiesProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  OpportunityActivitiesProvider call(String id) =>
      OpportunityActivitiesProvider._(argument: id, from: this);

  @override
  String toString() => r'opportunityActivitiesProvider';
}

@ProviderFor(opportunityProposals)
const opportunityProposalsProvider = OpportunityProposalsFamily._();

final class OpportunityProposalsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<ProposalItem>>,
          List<ProposalItem>,
          FutureOr<List<ProposalItem>>
        >
    with
        $FutureModifier<List<ProposalItem>>,
        $FutureProvider<List<ProposalItem>> {
  const OpportunityProposalsProvider._({
    required OpportunityProposalsFamily super.from,
    required String super.argument,
  }) : super(
         retry: nereusNoRetry,
         name: r'opportunityProposalsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$opportunityProposalsHash();

  @override
  String toString() {
    return r'opportunityProposalsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<ProposalItem>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<ProposalItem>> create(Ref ref) {
    final argument = this.argument as String;
    return opportunityProposals(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is OpportunityProposalsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$opportunityProposalsHash() =>
    r'71b5d7e0200a30f35a48e84e17cffbe25ee55579';

final class OpportunityProposalsFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<ProposalItem>>, String> {
  const OpportunityProposalsFamily._()
    : super(
        retry: nereusNoRetry,
        name: r'opportunityProposalsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  OpportunityProposalsProvider call(String id) =>
      OpportunityProposalsProvider._(argument: id, from: this);

  @override
  String toString() => r'opportunityProposalsProvider';
}
