import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/core/widgets/form_fields.dart';
import 'package:nereus_app/features/catalog/domain/journey_models.dart';
import 'package:nereus_app/features/catalog/providers/journey_providers.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/presentation/nubox_import_dialog.dart';
import 'package:nereus_app/features/crm/presentation/quote_create_dialog.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/providers/fichas_provider.dart';
import 'package:nereus_app/features/crm/presentation/stage_tasks_gate.dart';

const noSurveyQuoteMessage =
    'No se puede cotizar sin levantamiento. Registra el levantamiento de '
    'esta oportunidad y guárdalo completo; con eso queda lista para cotizar. '
    'Si esta oportunidad no lo necesita, desmarca "Exige levantamiento para '
    'cotizar" al editarla.';

/// Levantamientos de la oportunidad. Puede haber varios: uno por punto de
/// captación.
List<Levantamiento> surveysOfDeal(
  OpportunityItem deal,
  List<Levantamiento> all,
) => [
  for (final s in all)
    if (s.opportunityId == deal.id ||
        ((deal.surveyId ?? '').isNotEmpty && s.id == deal.surveyId))
      s,
];

/// Cuántos levantamientos completos pide la oportunidad: uno por punto de
/// captación (mínimo uno).
int requiredSurveys(OpportunityItem deal) =>
    deal.pointsCount > 1 ? deal.pointsCount : 1;

int completedSurveyCount(OpportunityItem deal, List<Levantamiento> all) =>
    surveysOfDeal(deal, all).where((s) => s.isCompleted).length;

/// La oportunidad exige levantamiento y aún no tiene completos todos los de
/// sus puntos de captación.
bool surveyMissing(OpportunityItem deal, List<Levantamiento> surveys) =>
    deal.requiresSurvey &&
    completedSurveyCount(deal, surveys) < requiredSurveys(deal);

/// Un levantamiento ya guardado con respuestas (el más reciente). Sirve para
/// prellenar la cotización. Null si ninguno está completo.
Levantamiento? completedSurveyOf(
  OpportunityItem deal,
  List<Levantamiento> surveys,
) {
  final done = surveysOfDeal(deal, surveys).where((s) => s.isCompleted);
  return done.lastOrNull;
}

/// Qué falta para poder cotizar, con el avance por punto de captación.
String noSurveyMessageFor(OpportunityItem deal, List<Levantamiento> surveys) {
  final total = requiredSurveys(deal);
  if (total <= 1) return noSurveyQuoteMessage;
  final done = completedSurveyCount(deal, surveys);
  return 'Esta oportunidad tiene $total puntos de captación y hay un '
      'levantamiento por cada uno. Van $done de $total completos; faltan '
      '${total - done}. Regístralos desde el cuadro Levantamiento. Si esta '
      'oportunidad no los necesita, desmarca "Exige levantamiento para '
      'cotizar" al editarla.';
}

/// Etapa Cotización a la que se pasa desde una etapa anterior. Null si la
/// oportunidad ya está ahí o más adelante.
OpportunityStageItem? quoteTargetStage(
  List<OpportunityStageItem> stages,
  OpportunityItem deal,
) {
  final sorted = [
    for (final s in stages)
      if (s.isVisible && !s.isClosed) s,
  ]..sort((a, b) => a.order.compareTo(b.order));
  final target = sorted
      .where((s) => s.name.toLowerCase().contains('cotiz'))
      .firstOrNull;
  if (target == null) return null;
  final current = stages.where((s) => s.id == deal.stageId).firstOrNull;
  if (current == null || current.id == target.id) return null;
  if (current.order >= target.order) return null;
  return target;
}

/// Mover a Cotización o más allá (sin cerrar como perdida) exige levantamiento.
bool movingToQuoteOrBeyond(
  List<OpportunityStageItem> stages,
  String stageId,
) {
  final target = stages.where((s) => s.id == stageId).firstOrNull;
  final quote = stages
      .where((s) => s.name.toLowerCase().contains('cotiz'))
      .firstOrNull;
  if (target == null || quote == null) return false;
  if (target.isClosed && !target.isWon) return false;
  return target.order >= quote.order;
}

Future<void> showNoSurveyDialog(
  BuildContext context, {
  OpportunityItem? deal,
  List<Levantamiento> surveys = const [],
}) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(
      deal != null && requiredSurveys(deal) > 1
          ? 'Faltan levantamientos'
          : 'Falta el levantamiento',
    ),
    content: Text(
      deal == null ? noSurveyQuoteMessage : noSurveyMessageFor(deal, surveys),
    ),
    actions: [
      FilledButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Entendido'),
      ),
    ],
  ),
);

/// "Pasar a Cotización": pide quién la prepara y para cuándo, mueve la
/// oportunidad y, si se quiere, abre de una vez la creación de la cotización.
/// Devuelve true si la oportunidad se movió.
Future<bool> showPassToQuote(
  BuildContext context,
  WidgetRef ref, {
  required OpportunityItem deal,
  required OpportunityStageItem target,
}) async {
  final surveys = await ref.read(levantamientoRepositoryProvider).list();
  final survey = completedSurveyOf(deal, surveys);
  if (!context.mounted) return false;
  if (surveyMissing(deal, surveys)) {
    await showNoSurveyDialog(context, deal: deal, surveys: surveys);
    return false;
  }
  final result = await showEntitySheet<_QuoteNext>(
    context: context,
    title: 'Pasar a ${target.name}',
    child: _PassToQuoteForm(deal: deal, target: target),
  );
  if (result == null) return false;
  if (context.mounted) {
    switch (result) {
      case _QuoteNext.create:
        await showQuoteCreateDialog(context, ref, deal: deal, survey: survey);
      case _QuoteNext.upload:
        await startNuboxImport(context, ref, deal: deal);
      case _QuoteNext.later:
        break;
    }
  }
  return true;
}

/// Qué se hace con la cotización al pasar de etapa.
enum _QuoteNext { create, upload, later }

class _PassToQuoteForm extends ConsumerStatefulWidget {
  const _PassToQuoteForm({required this.deal, required this.target});

  final OpportunityItem deal;
  final OpportunityStageItem target;

  @override
  ConsumerState<_PassToQuoteForm> createState() => _PassToQuoteFormState();
}

class _PassToQuoteFormState extends ConsumerState<_PassToQuoteForm> {
  final _notes = TextEditingController();
  String? _assignee;
  DateTime? _due;
  var _next = _QuoteNext.create;
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: _due ?? now.add(const Duration(days: 2)),
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (day != null && mounted) {
      setState(() => _due = DateTime(day.year, day.month, day.day, 18));
    }
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final repo = ref.read(crmRepositoryProvider);
    final deal = widget.deal;
    try {
      final moved = await moveDealOrAsk(
        context,
        repo,
        id: deal.id,
        stageId: widget.target.id,
      );
      if (!moved) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      final notes = _notes.text.trim();
      await repo.createActivity(
        opportunityId: deal.id,
        activityType: 'TASK',
        description: notes.isEmpty ? 'Preparar y enviar la cotización' : notes,
        scheduledAt: _due,
        assignedToId: _assignee,
        priority: 'high',
      );
      if (mounted) Navigator.pop(context, _next);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = userFacingErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final members = [
      for (final m
          in ref.watch(branchMembersProvider).value ?? const <BranchMember>[])
        if (m.isActive && (m.userId ?? '').isNotEmpty) m,
    ];
    final due = _due;
    return FormPad(
      busy: _busy,
      error: _error,
      onSubmit: _save,
      submitLabel: 'Pasar a ${widget.target.name}',
      children: [
        Text(
          '${widget.deal.title} se mueve a ${widget.target.name}. Con el '
          'levantamiento listo, se arma la cotización.',
        ),
        DropdownButtonFormField<String?>(
          isExpanded: true,
          // This Flutter SDK still reads `value` on DropdownButtonFormField.
          // ignore: deprecated_member_use
          value: members.any((m) => m.userId == _assignee) ? _assignee : null,
          decoration: const InputDecoration(
            labelText: 'Quién prepara la cotización',
          ),
          items: [
            const DropdownMenuItem(value: null, child: Text('Yo')),
            for (final m in members)
              DropdownMenuItem(
                value: m.userId,
                child: Text(m.userName ?? m.userEmail ?? m.userId!),
              ),
          ],
          onChanged: (v) => setState(() => _assignee = v),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Fecha límite para enviarla'),
          subtitle: Text(
            due == null ? 'Sin fecha por ahora' : NereusFormat.date(due),
          ),
          trailing: const Icon(Icons.event),
          onTap: _pickDue,
        ),
        TextField(
          controller: _notes,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Indicaciones para la cotización (opcional)',
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Cotización',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 6),
        SegmentedButton<_QuoteNext>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
              value: _QuoteNext.create,
              icon: Icon(Icons.edit_note, size: 18),
              label: Text('Crear cotización'),
            ),
            ButtonSegment(
              value: _QuoteNext.upload,
              icon: Icon(Icons.upload_file, size: 18),
              label: Text('Adjuntar PDF'),
            ),
            ButtonSegment(
              value: _QuoteNext.later,
              icon: Icon(Icons.schedule, size: 18),
              label: Text('Después'),
            ),
          ],
          selected: {_next},
          onSelectionChanged: (v) => setState(() => _next = v.first),
        ),
        const SizedBox(height: 6),
        Text(
          switch (_next) {
            _QuoteNext.create =>
              'Se abre el formulario con los datos del levantamiento.',
            _QuoteNext.upload =>
              'Se pide el PDF de Nubox y se lee para armar la cotización.',
            _QuoteNext.later => 'La cotización se arma más tarde.',
          },
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
