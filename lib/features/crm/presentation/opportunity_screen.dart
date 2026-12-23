import 'package:flutter/material.dart';
import 'package:nereus_app/features/crm/presentation/survey_plant_ask.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/access.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/breakpoints.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/async_body.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/core/widgets/page_header.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/catalog/domain/journey_models.dart';
import 'package:nereus_app/features/catalog/providers/journey_providers.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/domain/pipeline_fields.dart';
import 'package:nereus_app/features/crm/presentation/opportunity_quotes_panel.dart';
import 'package:nereus_app/features/crm/presentation/case_ownership.dart';
import 'package:nereus_app/features/crm/providers/sector_providers.dart';
import 'package:nereus_app/features/crm/presentation/deal_progress_hero.dart';
import 'package:nereus_app/features/crm/presentation/deal_survey_panel.dart';
import 'package:nereus_app/features/crm/presentation/deal_to_quote.dart';
import 'package:nereus_app/features/crm/presentation/deal_to_tech_meeting.dart';
import 'package:nereus_app/features/fichas/providers/fichas_provider.dart';
import 'package:nereus_app/features/crm/presentation/deal_tasks_board.dart';
import 'package:nereus_app/features/crm/presentation/deal_to_survey.dart';
import 'package:nereus_app/features/crm/presentation/kilde_client_card.dart';
import 'package:nereus_app/features/crm/presentation/kilde_flow.dart';
import 'package:nereus_app/features/crm/presentation/kilde_handoff_panel.dart';
import 'package:nereus_app/features/crm/presentation/rfi_create_dialog.dart';
import 'package:nereus_app/features/crm/presentation/opportunity_actions.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';
import 'package:nereus_app/features/crm/presentation/opportunity_form.dart';
import 'package:nereus_app/features/crm/presentation/opportunity_survey_panel.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/customers/domain/client_models.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/features/crm/providers/crm_refresh.dart';
import 'package:nereus_app/features/crm/presentation/stage_tasks_gate.dart';
import 'package:nereus_app/features/crm/presentation/sales_routes_ui.dart';

part 'opportunity_header_actions.dart';
part 'opportunity_panels.dart';

/// El levantamiento se ve desde la etapa de Levantamiento en adelante
/// (Cotización, Negociación, etc.), para revisarlo o corregirlo.
bool _inSurveyStage(List<OpportunityStageItem> stages, OpportunityItem deal) {
  final current = stages.where((s) => s.id == deal.stageId).firstOrNull;
  if (current == null) return false;
  final survey = stages
      .where((s) => s.name.toLowerCase().contains('levantamiento'))
      .firstOrNull;
  if (survey == null) return current.name.toLowerCase().contains('cotiz');
  return current.order >= survey.order;
}

/// Las cotizaciones se ven solo desde la etapa de Cotización en adelante.
bool _showQuotes(List<OpportunityStageItem> stages, OpportunityItem deal) {
  final quote = stages
      .where((s) => s.name.toLowerCase().contains('cotiz'))
      .firstOrNull;
  if (quote == null) return true;
  final current = stages.where((s) => s.id == deal.stageId).firstOrNull;
  if (current == null) return false;
  return current.order >= quote.order;
}

class OpportunityScreen extends ConsumerWidget {
  const OpportunityScreen({super.key, required this.opportunityId});

  final String opportunityId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = Access(ref.watch(sessionProvider).value);
    final canWriteModule = access.canWrite(NereusModules.customers);
    final detail = ref.watch(opportunityDetailProvider(opportunityId));
    final stages = ref.watch(opportunityStagesProvider);
    final activities = ref.watch(opportunityActivitiesProvider(opportunityId));
    final proposals = ref.watch(opportunityProposalsProvider(opportunityId));
    final clients = ref.watch(customerClientsProvider);
    final quotes = ref.watch(opportunityQuotesProvider(opportunityId));
    final role = ref.watch(sessionProvider).value?.currentBranch?.roleCode;
    final deal = detail.value;
    final canWrite = canWriteModule && caseEditable(deal?.canEdit);
    final session = ref.watch(sessionProvider).value;
    final foreign =
        deal != null &&
        isForeignCase(
          ownerId: deal.assignedToId,
          ownerLabel: deal.ownerLabel ?? deal.assignedToName,
          myUserId: session?.user?.id,
          myName: session?.user?.fullName,
          canEdit: deal.canEdit,
        );
    final currentStage = (stages.value ?? const <OpportunityStageItem>[])
        .where((s) => s.id == deal?.stageId)
        .firstOrNull;
    final canDeriveCase =
        deal != null &&
        showDeriveCase(
          canEdit: canWrite,
          stageAllowsDerivation: currentStage?.allowsDerivation ?? false,
          stageIsClosed: currentStage?.isClosed ?? false,
        );
    final hasPo =
        acceptedQuoteWithPo(
          quotes.value ?? const <KildeQuote>[],
          opportunityId: deal?.id ?? opportunityId,
        ) !=
        null;
    final canDerive = deriveEnabled(
      roleCode: role,
      hasSurvey: (deal?.surveyId ?? '').isNotEmpty,
      hasAcceptedQuoteWithPo: hasPo,
    );

    Future<void> reload() async {
      ref.invalidate(opportunityDetailProvider(opportunityId));
      ref.invalidate(opportunityQuotesProvider(opportunityId));
      ref.invalidate(opportunityActivitiesProvider(opportunityId));
      ref.invalidate(opportunityProposalsProvider(opportunityId));
      ref.invalidate(opportunityRoutesProvider(opportunityId));
      refreshCrm(ref);
    }

    Future<void> move(String stageId) async {
      // De Prospección a Levantamiento: se asigna quién y cuándo, y la ficha.
      if (deal != null) {
        final target = surveyTargetStage(stages.value ?? const [], deal);
        if (target != null && target.id == stageId) {
          if (await showPassToSurvey(context, deal: deal, target: target)) {
            await reload();
          }
          return;
        }
      }
      if (deal != null) {
        final tech = techMeetingTarget(stages.value ?? const [], deal, stageId);
        if (tech != null) {
          if (await showPassToTechMeeting(
            context,
            ref,
            deal: deal,
            target: tech,
          )) {
            await reload();
          }
          return;
        }
      }
      if (deal != null) {
        final quoteTarget = quoteTargetStage(stages.value ?? const [], deal);
        if (quoteTarget != null && quoteTarget.id == stageId) {
          if (await showPassToQuote(
            context,
            ref,
            deal: deal,
            target: quoteTarget,
          )) {
            await reload();
          }
          return;
        }
        if (movingToQuoteOrBeyond(stages.value ?? const [], stageId)) {
          final surveys = await ref
              .read(levantamientoRepositoryProvider)
              .list();
          if (surveyMissing(deal, surveys)) {
            if (context.mounted) {
              await showNoSurveyDialog(context, deal: deal, surveys: surveys);
            }
            return;
          }
        }
      }
      String? lostReasonId;
      if (movingToLost(stages.value ?? const [], stageId)) {
        final reasons = await ref.read(lostReasonsProvider.future);
        if (!context.mounted) return;
        lostReasonId = await askLostReason(context, reasons);
        if (lostReasonId == null || lostReasonId.isEmpty) return;
      }
      try {
        if (!context.mounted) return;
        final moved = await moveDealOrAsk(
          context,
          ref.read(crmRepositoryProvider),
          id: opportunityId,
          stageId: stageId,
          lostReasonId: lostReasonId,
        );
        if (moved) await reload();
      } on Object catch (error) {
        if (context.mounted) showFriendlyError(context, error);
      }
    }

    Future<void> editDeal() async {
      if (deal == null) return;
      final saved = await showEntitySheet<bool>(
        context: context,
        title: 'Editar oportunidad',
        child: OpportunityForm(
          stages: stages.value ?? const <OpportunityStageItem>[],
          clients: clients.value ?? const <ClientItem>[],
          initial: deal,
        ),
      );
      if (saved ?? false) await reload();
    }

    Future<void> deleteDeal() async {
      if (deal == null) return;
      final ok = await confirmAction(
        context,
        title: 'Eliminar oportunidad',
        message: '¿Seguro que deseas eliminar "${deal.title}"?',
        confirmLabel: 'Eliminar',
        destructive: true,
      );
      if (!ok || !context.mounted) return;
      try {
        await ref.read(crmRepositoryProvider).deleteOpportunity(opportunityId);
        refreshCrm(ref);
        if (context.mounted) context.go('/pipeline');
      } on Object catch (error) {
        if (context.mounted) showFriendlyError(context, error);
      }
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          PageHeader(
            onBack: () => context.go('/pipeline'),
            backTooltip: 'Volver al pipeline',
            title: deal?.title ?? 'Oportunidad',
            subtitle: [
              if (deal?.clientName != null) deal!.clientName!,
              if (deal != null) clp(deal.estimatedValue),
              if ((deal?.pointsCount ?? 0) > 0) '${deal!.pointsCount} puntos',
              if (chileRegions[deal?.region] case final region?) region,
              if (ref
                      .watch(sectorsProvider)
                      .value
                      ?.where((row) => row.id == deal?.sectorId)
                      .firstOrNull
                  case final sector?)
                sector.name,
              if (deal?.expectedCloseDate != null)
                'Cierre ${NereusFormat.date(deal!.expectedCloseDate)}',
              if (deal != null && deal.probability > 0)
                '${deal.probability.round()}%',
              if ((deal?.lostReasonName ?? deal?.lostReasonText ?? '')
                  .isNotEmpty)
                'Pérdida: ${deal!.lostReasonName ?? deal.lostReasonText}',
            ].join(' · '),
            actions: _opportunityHeaderActions(
              compact: context.isCompact,
              canWrite: canWrite,
              showDerive: kildeIsLead(role),
              showDeriveCase: canDeriveCase,
              onDeriveCase: () async {
                if (await showDeriveCaseDialog(context, ref, deal: deal!)) {
                  await reload();
                }
              },
              canDerive: canDerive,
              deal: deal,
              onFicha360: () => context.go('/clients/${deal?.clientId}'),
              onConsulta: () => _askRfi(context, ref, deal!),
              onFicha: () => _openSurvey(context, ref, deal!),
              onDerive: () => _derive(context, ref, deal!),
              onEdit: editDeal,
              onDelete: deleteDeal,
            ),
          ),
          Expanded(
            child: AsyncBody(
              isLoading: detail.isLoading,
              hasError: detail.hasError,
              isEmpty: detail.hasError || detail.isLoading,
              errorMessage: userFacingErrorMessage(detail.error ?? 'Error'),
              isNetworkError: isNetworkFailure(detail.error ?? 'Error'),
              onRetry: reload,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                children: [
                  if (foreign)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: CaseOwnerBanner(
                        ownerLabel: deal.ownerLabel ?? deal.assignedToName,
                        canEdit: canWrite,
                        nextAction: deal.nextActionLabel,
                      ),
                    ),
                  if ((deal?.stromProjectId ?? '').isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton.tonalIcon(
                          onPressed: () => context.go(
                            '/strom/${deal?.stromProjectId}',
                          ),
                          icon: const Icon(
                            Icons.account_tree_outlined,
                            size: 16,
                          ),
                          label: Text(
                            'Proyecto Strøm ${deal?.stromProjectId}',
                          ),
                        ),
                      ),
                    ),
                  if (kildeIsLead(role) && deal != null && !canDerive)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _DeriveChecklist(
                        hasSurvey: (deal.surveyId ?? '').isNotEmpty,
                        hasAccepted: (quotes.value ?? const <KildeQuote>[]).any(
                          (q) =>
                              q.opportunityId == deal.id &&
                              q.status == 'accepted',
                        ),
                        hasPo: hasPo,
                      ),
                    ),
                  if (deal != null)
                    _StagePicker(
                      stages: stages.value ?? const [],
                      currentId: deal.stageId,
                      notes: deal.notes,
                      enabled: canWrite,
                      onMove: move,
                    ),
                  const SizedBox(height: 16),
                  if (deal != null) ...[
                    DealProgressHero(
                      deal: deal,
                      tasks: activities.value ?? const [],
                      quotes: [
                        for (final q in quotes.value ?? const <KildeQuote>[])
                          if (q.opportunityId == deal.id) q,
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Tareas a la izquierda; levantamiento y cotizaciones a la
                    // derecha. En pantallas angostas, una debajo de otra.
                    LayoutBuilder(
                      builder: (context, box) {
                        final tasksBoard = DealTasksBoard(
                          opportunityId: deal.id,
                          items: activities.value ?? const [],
                          loading: activities.isLoading,
                          canWrite: canWrite,
                          foreignOwner: foreign
                              ? (deal.ownerLabel ?? deal.assignedToName ?? '')
                              : null,
                          onChanged: reload,
                        );
                        final side = [
                          OpportunityRoutesCard(
                            opportunityId: deal.id,
                            canWrite: canWrite,
                            onChanged: reload,
                          ),
                          const SizedBox(height: 16),
                          if ((deal.surveyId ?? '').isNotEmpty ||
                              _inSurveyStage(
                                stages.value ?? const [],
                                deal,
                              )) ...[
                            DealSurveyPanel(
                              deal: deal,
                              canWrite: canWrite,
                              onChanged: reload,
                            ),
                            const SizedBox(height: 16),
                          ],
                          if (_showQuotes(stages.value ?? const [], deal))
                            OpportunityQuotesPanel(
                              deal: deal,
                              canWrite: canWrite,
                            ),
                        ];
                        if (box.maxWidth < 1100) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              tasksBoard,
                              const SizedBox(height: 16),
                              ...side,
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 7, child: tasksBoard),
                            const SizedBox(width: 16),
                            Expanded(
                              flex: 5,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: side,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 16),
                  // Detalle de ítems: ya no se usa (la cotización es el bloque
                  // Cotización). Solo se muestra si la oportunidad ya tiene.
                  if ((proposals.value ?? const []).isNotEmpty) ...[
                    _Proposals(
                      items: proposals.value ?? const [],
                      loading: false,
                      onAdd: null,
                      onDelete: canWrite
                          ? (id) => _deleteProposal(context, ref, id, reload)
                          : null,
                    ),
                    const SizedBox(height: 16),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _askRfi(
    BuildContext context,
    WidgetRef ref,
    OpportunityItem deal,
  ) async {
    final draft = await askRfi(context);
    if (draft == null || !context.mounted) return;
    try {
      await ref
          .read(crmRepositoryProvider)
          .createRfi(
            question: draft.question,
            blocking: draft.blocking,
            clientId: deal.clientId,
            opportunityId: deal.id,
          );
      ref.invalidate(kildeRfisProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Consulta creada.')),
      );
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _openSurvey(
    BuildContext context,
    WidgetRef ref,
    OpportunityItem deal,
  ) async {
    final existing = deal.surveyId;
    if (existing != null && existing.isNotEmpty) {
      // Se ve y se llena aquí mismo, sin salir de la oportunidad.
      await showOpportunitySurvey(
        context,
        surveyId: existing,
        clientId: deal.clientId,
      );
      if (context.mounted) ref.invalidate(opportunityDetailProvider(deal.id));
      return;
    }
    final questions = TextEditingController();
    final responseOn = TextEditingController();
    final meetingOn = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ficha de levantamiento'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: responseOn,
              decoration: const InputDecoration(
                labelText: 'Fecha de respuesta de la cotización (AAAA-MM-DD)',
              ),
            ),
            TextField(
              controller: questions,
              decoration: const InputDecoration(
                labelText: 'Dudas u objeciones',
              ),
              maxLines: 3,
            ),
            TextField(
              controller: meetingOn,
              decoration: const InputDecoration(
                labelText: 'Reunión de resolución (AAAA-MM-DD)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Crear'),
          ),
        ],
      ),
    );
    final doubts = questions.text.trim();
    final response = responseOn.text.trim();
    final meeting = meetingOn.text.trim();
    questions.dispose();
    responseOn.dispose();
    meetingOn.dispose();
    if (ok != true) return;
    if (!context.mounted) return;
    try {
      final id = await openWithPlantAsk<String>(
        context,
        clientId: deal.clientId,
        open: (plantId) => ref
            .read(crmRepositoryProvider)
            .openLevantamiento(
              opportunityId: deal.id,
              title: 'Levantamiento ${deal.title}',
              quoteResponseOn: response.isEmpty ? null : response,
              openQuestions: doubts.isEmpty ? null : doubts,
              resolutionMeetingOn: meeting.isEmpty ? null : meeting,
              resolutionMeetingDone: meeting.isNotEmpty,
              plantId: plantId,
            ),
      );
      if (id == null) return;
      ref.invalidate(opportunityDetailProvider(opportunityId));
      if (!context.mounted) return;
      await showOpportunitySurvey(
        context,
        surveyId: id,
        clientId: deal.clientId,
      );
      if (context.mounted) {
        ref.invalidate(opportunityDetailProvider(opportunityId));
      }
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _derive(
    BuildContext context,
    WidgetRef ref,
    OpportunityItem deal,
  ) async {
    KildeHandoff handoff;
    try {
      handoff = await ref
          .read(crmRepositoryProvider)
          .derivationPreview(deal.id);
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
      return;
    }
    if (!context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Derivar a Strøm'),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: KildeHandoffPanel(handoff: handoff),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Derivar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final projectId = await ref
          .read(crmRepositoryProvider)
          .deriveToStrom(deal.id);
      ref.invalidate(opportunityDetailProvider(deal.id));
      refreshCrm(ref);
      final clientId = deal.clientId;
      if (clientId != null && clientId.isNotEmpty) {
        ref.invalidate(kildeClient360Provider(clientId));
      }
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              projectId.isEmpty
                  ? 'Derivado a Strøm.'
                  : 'Derivado a Strøm ($projectId).',
            ),
          ),
        );
      }
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _deleteProposal(
    BuildContext context,
    WidgetRef ref,
    String id,
    Future<void> Function() reload,
  ) async {
    try {
      await ref.read(crmRepositoryProvider).deleteProposal(id);
      await reload();
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }
}
