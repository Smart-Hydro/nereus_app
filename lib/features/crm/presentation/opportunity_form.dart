import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/widgets/form_fields.dart';
import 'package:nereus_app/features/crm/domain/commune_options.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/pipeline_fields.dart';
import 'package:nereus_app/features/crm/presentation/opportunity_extra_fields.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/customers/domain/client_models.dart';

class OpportunityForm extends ConsumerStatefulWidget {
  const OpportunityForm({
    super.key,
    required this.stages,
    required this.clients,
    this.initialClientId,
    this.initial,
    this.initialClientName,
    this.initialLeadId,
    this.initialTitle,
    this.initialRegion,
    this.initialCommune,
    this.lockStage = false,
  });

  final List<OpportunityStageItem> stages;
  final List<ClientItem> clients;
  final String? initialClientId;
  final OpportunityItem? initial;
  final String? initialClientName;
  final String? initialLeadId;
  final String? initialTitle;

  /// Región (código del prospecto) y comuna con que nace la oportunidad.
  final String? initialRegion;
  final String? initialCommune;

  /// La etapa viene dada (Prospección al crear desde un prospecto).
  final bool lockStage;

  @override
  ConsumerState<OpportunityForm> createState() => _OpportunityFormState();
}

class _OpportunityFormState extends ConsumerState<OpportunityForm> {
  late final _title = TextEditingController(
    text: widget.initial?.title ?? widget.initialTitle ?? '',
  );
  late final _points = TextEditingController(
    text: (widget.initial?.pointsCount ?? 0) > 0
        ? '${widget.initial!.pointsCount}'
        : '',
  );
  late var _region =
      widget.initial?.region ?? pipelineRegionOfLead(widget.initialRegion);
  late final _commune = TextEditingController(
    text:
        widget.initial?.commune ??
        (matchCommune(
              communesOfPipelineRegion(_region),
              widget.initialCommune ?? '',
            ) ??
            ''),
  );
  late String? _sectorId = widget.initial?.sectorId;
  late final _stages = [
    for (final stage in widget.stages)
      if (stage.isVisible || stage.id == widget.initial?.stageId) stage,
  ];
  late final _value = TextEditingController(
    text: widget.initial != null && widget.initial!.estimatedValue > 0
        ? widget.initial!.estimatedValue.round().toString()
        : '',
  );
  late final _notes = TextEditingController(text: widget.initial?.notes ?? '');
  late String? _stageId =
      widget.initial?.stageId ?? (_stages.isEmpty ? null : _stages.first.id);
  late String? _clientId = widget.initial?.clientId ?? widget.initialClientId;
  late DateTime? _closeDate = widget.initial?.expectedCloseDate != null
      ? DateTime.tryParse(widget.initial!.expectedCloseDate!)
      : null;
  late var _requiresSurvey = widget.initial?.requiresSurvey ?? true;
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _value.dispose();
    _notes.dispose();
    _points.dispose();
    _commune.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial = _closeDate ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now.subtract(const Duration(days: 365)))
          ? now
          : initial,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 3)),
    );
    if (picked != null && mounted) setState(() => _closeDate = picked);
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    final stageId = _stageId;
    if (title.isEmpty || stageId == null) {
      setState(() => _error = 'Título y etapa son obligatorios.');
      return;
    }
    final commune = checkedCommune(
      communesOfPipelineRegion(_region),
      _commune.text,
      saved: widget.initial?.commune ?? '',
    );
    if (commune == null) {
      setState(() => _error = 'Elige una comuna de la región seleccionada.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final close = _closeDate;
      final closeStr = close == null
          ? null
          : '${close.year.toString().padLeft(4, '0')}-'
                '${close.month.toString().padLeft(2, '0')}-'
                '${close.day.toString().padLeft(2, '0')}';
      final estValue = double.tryParse(_value.text.replaceAll('.', '')) ?? 0;
      final repo = ref.read(crmRepositoryProvider);
      final extras = OpportunityExtras(
        points: int.tryParse(_points.text) ?? 0,
        region: _region,
        commune: commune,
        sectorId: _sectorId,
        requiresSurvey: _requiresSurvey,
      );
      if (widget.initial == null) {
        await repo.createOpportunity(
          title: title,
          stageId: stageId,
          clientId: _clientId,
          leadId: widget.initialLeadId,
          estimatedValue: estValue,
          expectedCloseDate: closeStr,
          notes: _notes.text.trim(),
          extras: extras,
        );
      } else {
        await repo.updateOpportunity(
          id: widget.initial!.id,
          title: title,
          stageId: stageId,
          clientId: _clientId,
          estimatedValue: estValue,
          expectedCloseDate: closeStr,
          notes: _notes.text.trim(),
          extras: extras,
        );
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
    final close = _closeDate;
    final stageIds = {for (final s in _stages) s.id};
    final validStageId = stageIds.contains(_stageId)
        ? _stageId
        : (_stages.isEmpty ? null : _stages.first.id);
    final clientNames = {for (final c in widget.clients) c.id: c.name};
    // La empresa del prospecto puede no estar en la lista de clientes.
    final preset = widget.initialClientName;
    if (preset != null && widget.initialClientId != null) {
      clientNames.putIfAbsent(widget.initialClientId!, () => preset);
    }
    final validClientId = clientNames.containsKey(_clientId) ? _clientId : null;
    // Una oportunidad de prospecto no pide cliente: el cliente llega cuando
    // el prospecto se convierte. La de cliente tampoco tiene prospecto.
    final ofProspect =
        widget.initialLeadId != null || widget.initial?.leadId != null;

    return FormPad(
      busy: _busy,
      error: _error,
      onSubmit: _save,
      submitLabel: widget.initial == null ? 'Crear' : 'Guardar',
      children: [
        TextField(
          controller: _title,
          decoration: const InputDecoration(labelText: 'Título'),
          textInputAction: TextInputAction.next,
        ),
        DropdownButtonFormField<String>(
          isExpanded: true,
          // This Flutter SDK still reads `value` on DropdownButtonFormField.
          // ignore: deprecated_member_use
          value: validStageId,
          decoration: InputDecoration(
            labelText: 'Etapa',
            helperText: widget.lockStage
                ? 'Nace en esta etapa; después avanza en el Pipeline.'
                : null,
          ),
          items: [
            for (final stage in _stages)
              DropdownMenuItem(value: stage.id, child: Text(stage.name)),
          ],
          onChanged: widget.lockStage
              ? null
              : (value) => setState(() => _stageId = value),
        ),
        if (!ofProspect)
          DropdownButtonFormField<String?>(
            isExpanded: true,
            // This Flutter SDK still reads `value` on DropdownButtonFormField.
            // ignore: deprecated_member_use
            value: validClientId,
            decoration: const InputDecoration(labelText: 'Cliente'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Sin cliente')),
              for (final entry in clientNames.entries)
                DropdownMenuItem(value: entry.key, child: Text(entry.value)),
            ],
            onChanged: widget.initialClientId == null
                ? (value) => setState(() => _clientId = value)
                : null,
          ),
        OpportunityExtraFields(
          points: _points,
          region: _region,
          commune: _commune,
          sectorId: _sectorId,
          onRegion: (value) => setState(() => _region = value),
          onSector: (value) => _sectorId = value,
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Cierre esperado'),
          subtitle: Text(
            close == null ? 'Sin fecha' : NereusFormat.dateOf(close),
          ),
          trailing: const Icon(Icons.event),
          onTap: _pickDate,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Exige levantamiento para cotizar'),
          subtitle: const Text(
            'Con esto activo no se cotiza hasta tener el levantamiento '
            'completo. Desmárcalo si esta oportunidad no lo necesita.',
          ),
          value: _requiresSurvey,
          onChanged: _busy ? null : (v) => setState(() => _requiresSurvey = v),
        ),
        TextField(
          controller: _notes,
          decoration: const InputDecoration(
            labelText: 'Notas técnicas o comerciales',
          ),
          maxLines: 2,
        ),
      ],
    );
  }
}
