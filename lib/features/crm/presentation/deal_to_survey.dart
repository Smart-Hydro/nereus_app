import 'package:flutter/material.dart';
import 'package:nereus_app/features/crm/presentation/survey_plant_ask.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/core/widgets/form_fields.dart';
import 'package:nereus_app/features/catalog/domain/journey_models.dart';
import 'package:nereus_app/features/catalog/providers/journey_providers.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/presentation/stage_tasks_gate.dart';

/// Etapa a la que se pasa desde Prospección: Levantamiento, o la siguiente
/// visible si la sucursal la llama distinto. Null si no corresponde.
OpportunityStageItem? surveyTargetStage(
  List<OpportunityStageItem> stages,
  OpportunityItem deal,
) {
  final sorted = [
    for (final s in stages)
      if (s.isVisible) s,
  ]..sort((a, b) => a.order.compareTo(b.order));
  final index = sorted.indexWhere((s) => s.id == deal.stageId);
  if (index < 0) return null;
  final current = sorted[index].name.toLowerCase();
  if (!current.contains('prospecc')) return null;
  return sorted
          .where((s) => s.name.toLowerCase().contains('levantamiento'))
          .firstOrNull ??
      (index + 1 < sorted.length ? sorted[index + 1] : null);
}

/// "Pasar a Levantamiento": mueve la oportunidad, programa la visita con
/// responsable y fecha, y deja lista la ficha. Devuelve true si se hizo.
Future<bool> showPassToSurvey(
  BuildContext context, {
  required OpportunityItem deal,
  required OpportunityStageItem target,
}) async {
  final done = await showEntitySheet<bool>(
    context: context,
    title: 'Pasar a ${target.name}',
    child: _PassToSurveyForm(deal: deal, target: target),
  );
  return done ?? false;
}

class _PassToSurveyForm extends ConsumerStatefulWidget {
  const _PassToSurveyForm({required this.deal, required this.target});

  final OpportunityItem deal;
  final OpportunityStageItem target;

  @override
  ConsumerState<_PassToSurveyForm> createState() => _PassToSurveyFormState();
}

class _PassToSurveyFormState extends ConsumerState<_PassToSurveyForm> {
  final _notes = TextEditingController();
  String? _assignee;
  DateTime? _when;
  late var _createSheet = (widget.deal.surveyId ?? '').isEmpty;
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickWhen() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: _when ?? now.add(const Duration(days: 1)),
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_when ?? DateTime(0, 1, 1, 9)),
    );
    if (time == null || !mounted) return;
    setState(
      () => _when = DateTime(
        day.year,
        day.month,
        day.day,
        time.hour,
        time.minute,
      ),
    );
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
        activityType: 'VISIT',
        description: notes.isEmpty ? 'Levantamiento en terreno' : notes,
        scheduledAt: _when,
        assignedToId: _assignee,
        priority: 'high',
      );
      if (_createSheet) {
        if (!mounted) return;
        final opened = await openWithPlantAsk<String>(
          context,
          clientId: deal.clientId,
          open: (plantId) => repo.openLevantamiento(
            opportunityId: deal.id,
            title: 'Levantamiento ${deal.title}',
            plantId: plantId,
          ),
        );
        // Cancelar la planta no deshace la visita ya agendada: el
        // levantamiento se registra después desde la oportunidad.
        if (opened == null) {
          if (mounted) Navigator.pop(context, true);
          return;
        }
      }
      if (mounted) Navigator.pop(context, true);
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
    final when = _when;
    return FormPad(
      busy: _busy,
      error: _error,
      onSubmit: _save,
      submitLabel: 'Pasar a ${widget.target.name}',
      children: [
        Text(
          '${widget.deal.title} se mueve a ${widget.target.name} y se agenda '
          'la visita para levantar la información.',
        ),
        DropdownButtonFormField<String?>(
          isExpanded: true,
          // This Flutter SDK still reads `value` on DropdownButtonFormField.
          // ignore: deprecated_member_use
          value: members.any((m) => m.userId == _assignee) ? _assignee : null,
          decoration: const InputDecoration(
            labelText: 'Quién hace el levantamiento',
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
          title: const Text('Fecha y hora de la visita'),
          subtitle: Text(
            when == null ? 'Sin fecha por ahora' : NereusFormat.dateTime(when),
          ),
          trailing: const Icon(Icons.event),
          onTap: _pickWhen,
        ),
        TextField(
          controller: _notes,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Qué hay que levantar (opcional)',
          ),
        ),
        if ((widget.deal.surveyId ?? '').isEmpty)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Crear la ficha de levantamiento'),
            subtitle: const Text('Queda lista para llenarla en terreno.'),
            value: _createSheet,
            onChanged: (v) => setState(() => _createSheet = v),
          ),
      ],
    );
  }
}
