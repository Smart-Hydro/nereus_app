import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:nereus_app/features/crm/presentation/survey_plant_ask.dart';

import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:nereus_app/features/fichas/data/levantamiento_outbox.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/breakpoints.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/async_body.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/core/widgets/form_fields.dart';
import 'package:nereus_app/core/widgets/page_header.dart';
import 'package:nereus_app/features/catalog/providers/journey_providers.dart';
import 'package:nereus_app/features/customers/domain/client_models.dart';
import 'package:nereus_app/features/fichas/domain/kilde_autofill.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/fichas/domain/kilde_form.dart';
import 'package:nereus_app/features/fichas/domain/device_location.dart';
import 'package:nereus_app/features/fichas/domain/ficha_mapping.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/presentation/ficha_ui.dart';
import 'package:nereus_app/features/fichas/presentation/levantamiento_pdf_action.dart';
import 'package:nereus_app/features/fichas/providers/fichas_provider.dart';
import 'package:nereus_app/features/fichas/providers/levantamiento_sync.dart';

part 'levantamiento_fill_widgets.dart';

class LevantamientoFillScreen extends ConsumerStatefulWidget {
  const LevantamientoFillScreen({
    super.key,
    required this.surveyId,
    this.clientId,
    this.onSaved,
    this.onDirtyChanged,
    this.onOpenSurvey,
  });

  final String surveyId;
  final String? clientId;

  /// Si se pasa, se llama en vez de navegar tras guardar (uso embebido).
  final VoidCallback? onSaved;

  /// Uso embebido: abre otro levantamiento de la misma oportunidad (otro punto
  /// de captación). Sin él no se ofrece agregar puntos.
  final ValueChanged<String>? onOpenSurvey;

  /// Avisa cuando hay respuestas sin guardar (`true`) o cuando se guardan (`false`).
  final ValueChanged<bool>? onDirtyChanged;

  @override
  ConsumerState<LevantamientoFillScreen> createState() =>
      _LevantamientoFillScreenState();
}

class _LevantamientoFillScreenState
    extends ConsumerState<LevantamientoFillScreen> {
  final _answers = <String, Object?>{};
  final _errors = <String, String?>{};
  final _contact = TextEditingController();
  String? _clientId;

  /// Respuesta ya guardada de este levantamiento: se muestra y se corrige.
  String? _responseId;

  /// Pasadas ya guardadas de este levantamiento y si se está llenando una
  /// nueva (se guarda como otra respuesta, sin pisar las anteriores).
  var _passes = 0;
  var _newPass = false;
  bool _loaded = false;
  bool _busy = false;
  bool _dirty = false;
  final _keys = <GlobalKey>[];
  var _current = 0;

  /// Sección que está arriba en pantalla, para resaltarla en el índice.
  void _trackSection(List<GlobalKey> keys, int count) {
    var best = 0;
    for (var i = 0; i < count; i++) {
      final box = keys[i].currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached) continue;
      if (box.localToGlobal(Offset.zero).dy <= 220) best = i;
    }
    if (best != _current) setState(() => _current = best);
  }

  Widget _clientPicker(List<ClientItem>? clients, bool readOnly) {
    final list = clients ?? const <ClientItem>[];
    return SelectField<String>(
      label: 'Cliente *',
      value: _clientId,
      items: [for (final client in list) client.id],
      itemLabel: (id) {
        final match = list.where((c) => c.id == id);
        if (match.isEmpty) return 'Cliente';
        final client = match.first;
        final code = client.clientCode;
        return code == null || code.isEmpty
            ? client.name
            : '${client.name} · $code';
      },
      onChanged: readOnly
          ? null
          : (value) {
              setState(() => _clientId = value);
              _markDirty();
            },
    );
  }

  void _markDirty() {
    _scheduleDraft();
    if (_dirty) return;
    _dirty = true;
    widget.onDirtyChanged?.call(true);
  }

  Timer? _draftTimer;

  String get _draftKey => 'lev/draft/${widget.surveyId}';

  /// Guarda lo escrito en el teléfono cada vez que se detiene la edición: si
  /// la app se cierra o el teléfono se queda sin batería, no se pierde nada.
  void _scheduleDraft() {
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 700), _saveDraft);
  }

  Future<void> _saveDraft() async {
    try {
      await ref.read(readCacheProvider).putJson(_draftKey, {
        'answers': _answers,
        'contact': _contact.text,
        'clientId': _clientId,
        'savedAt': DateTime.now().toIso8601String(),
      });
    } on Object {
      // El borrador es un extra: si no se puede guardar, se sigue igual.
    }
  }

  Future<void> _clearDraft() async {
    _draftTimer?.cancel();
    try {
      await ref.read(readCacheProvider).putJson(_draftKey, {'answers': null});
    } on Object {
      // Nada que limpiar.
    }
  }

  /// Devuelve lo que había quedado sin guardar la última vez.
  Future<void> _restoreDraft() async {
    try {
      final draft = await ref.read(readCacheProvider).getJson(_draftKey);
      final saved = draft?['answers'];
      if (saved is! Map || saved.isEmpty) return;
      _answers.addAll(Map<String, Object?>.from(saved));
      final contact = draft?['contact'];
      if (contact is String && contact.isNotEmpty) _contact.text = contact;
      _clientId ??= draft?['clientId'] as String?;
      _dirty = true;
      widget.onDirtyChanged?.call(true);
      _restored = true;
    } on Object {
      // Sin borrador legible se parte de lo guardado.
    }
  }

  var _restored = false;

  @override
  void initState() {
    super.initState();
    _clientId = widget.clientId;
    _loadPrevious();
  }

  Future<void> _loadPrevious() async {
    await _addEvidenceQuestions();
    try {
      final all = await ref
          .read(levantamientoRepositoryProvider)
          .responses(surveyId: widget.surveyId);
      final latest =
          ([...all]..sort(
                (a, b) => (a.createdAt ?? DateTime(0)).compareTo(
                  b.createdAt ?? DateTime(0),
                ),
              ))
              .lastOrNull;
      _passes = all.length;
      if (latest != null) {
        _responseId = latest.id;
        _answers.addAll(latest.answers);
        final merged = mergedEvidenceUrls(latest.answers);
        if (merged.isNotEmpty) _answers['evidencias'] = merged;
        _contact.text = latest.contact ?? '';
      }
    } on Object {
      // Sin respuesta previa legible, se llena desde cero.
    }
    await _autofill();
    await _restoreDraft();
    if (mounted) setState(() => _loaded = true);
    if (_restored && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          showFriendlyOk(
            context,
            'Recuperamos lo que tenías sin guardar en este levantamiento.',
          );
        }
      });
    }
  }

  /// Rellena con lo que el CRM ya sabe (empresa, contacto, región, ejecutivo…)
  /// lo que aún está vacío, para no pedir dos veces el mismo dato.
  Future<void> _autofill() async {
    try {
      final survey = await ref
          .read(levantamientoRepositoryProvider)
          .retrieve(widget.surveyId);
      final crm = ref.read(crmRepositoryProvider);
      final opportunityId = survey.opportunityId ?? '';
      final deal = opportunityId.isEmpty
          ? null
          : await crm.retrieve(opportunityId);
      final leadId = deal?.leadId ?? '';
      final lead = leadId.isEmpty ? null : await crm.lead(leadId);
      final clientId = survey.clientId ?? deal?.clientId ?? widget.clientId;
      ClientItem? client;
      if (clientId != null && clientId.isNotEmpty) {
        final all = await ref.read(customerClientsProvider.future);
        client = all.where((c) => c.id == clientId).firstOrNull;
      }
      final known = kildeAutofill(
        deal: deal,
        lead: lead,
        client: client,
        executive: ref.read(sessionProvider).value?.user?.fullName,
      );
      final ids = {for (final q in survey.questions) q.id};
      final filled = fillBlankAnswers(_answers, {
        for (final entry in known.entries)
          if (ids.contains(entry.key)) entry.key: entry.value,
      });
      if (filled.length != _answers.length ||
          filled.entries.any((e) => _answers[e.key] != e.value)) {
        _answers
          ..clear()
          ..addAll(filled);
        // Vienen del CRM, no de una edición: no marcan el formulario como
        // modificado, pero quedan en las respuestas al guardar.
      }
    } on Object {
      // Sin los datos del CRM el formulario se llena a mano, como siempre.
    }
  }

  /// Los levantamientos Kilde creados antes no traen las preguntas de
  /// imágenes y documentos: se agregan al final, sin tocar lo ya respondido.
  Future<void> _addEvidenceQuestions() async {
    try {
      final repo = ref.read(levantamientoRepositoryProvider);
      final survey = await repo.retrieve(widget.surveyId);
      final upgraded = withKildeEvidence(survey.questions);
      if (upgraded == null) return;
      await repo.save(
        id: survey.id,
        title: survey.title,
        questions: upgraded,
      );
      ref.invalidate(levantamientoDetailProvider(widget.surveyId));
    } on Object {
      // Si no se puede actualizar, el formulario sigue con sus preguntas.
    }
  }

  @override
  void dispose() {
    // Lo último escrito (menos de un segundo) también se guarda al salir.
    if (_dirty && (_draftTimer?.isActive ?? false)) unawaited(_saveDraft());
    _draftTimer?.cancel();
    _contact.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(levantamientoDetailProvider(widget.surveyId));
    final clients = ref.watch(customerClientsProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          PageHeader(
            // Embebido (hoja de la oportunidad) no hay a dónde volver.
            onBack: widget.onSaved == null
                ? () => context.go('/levantamientos')
                : null,
            backTooltip: 'Volver a levantamientos',
            title: detail.value?.title ?? 'Levantamiento',
            actions: [
              if (_loaded &&
                  _passes > 0 &&
                  !_newPass &&
                  (detail.value?.status.toUpperCase() ?? '') == 'ACTIVE')
                OutlinedButton.icon(
                  onPressed: _startNewPass,
                  icon: const Icon(LucideIcons.copyPlus, size: 16),
                  label: const Text('Nueva pasada'),
                ),
              if (_loaded &&
                  widget.onOpenSurvey != null &&
                  (detail.value?.opportunityId ?? '').isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => _addPoint(detail.value!),
                  icon: const Icon(LucideIcons.plus, size: 16),
                  label: const Text('Agregar otro punto de captación'),
                ),
              LevantamientoPdfButton(
                surveyId: widget.surveyId,
                unsaved: _dirty,
              ),
            ],
            subtitle: [
              if ((detail.value?.opportunityId ?? '').isNotEmpty)
                'Llénalo en terreno. Queda guardado en la oportunidad.'
              else
                'Llénalo en terreno. Lo que respondas se guarda en la ficha del cliente.',
              if (_loaded && (_passes > 0 || _newPass))
                'Pasada ${_newPass ? _passes + 1 : _passes}.',
            ].join(' '),
          ),
          Expanded(
            child: AsyncBody(
              isLoading: detail.isLoading || !_loaded,
              hasError: detail.hasError,
              // Hasta terminar de cargar las respuestas y los datos del CRM no
              // se dibuja el formulario: los campos de texto toman su valor
              // inicial una sola vez y quedarían vacíos.
              isEmpty: detail.value == null || !_loaded,
              onRetry: () =>
                  ref.invalidate(levantamientoDetailProvider(widget.surveyId)),
              emptyMessage: 'No encontramos este formulario.',
              child: Builder(
                builder: (context) {
                  final survey = detail.value!;
                  final isReadOnly = survey.status.toUpperCase() != 'ACTIVE';
                  final questions = survey.questions;
                  final groups = _groups(questions);
                  while (_keys.length < groups.length) {
                    _keys.add(GlobalKey());
                  }
                  final keys = _keys;
                  final stats = _stats(questions);
                  final ofOpportunity = (survey.opportunityId ?? '').isNotEmpty;
                  final counts = [
                    for (final (_, items) in groups) _groupCount(items),
                  ];
                  final titles = [
                    for (final (title, _) in groups) title ?? 'General',
                  ];

                  Widget hero() => _SurveyHero(
                    filled: stats.$1,
                    total: stats.$2,
                    requiredOnly: stats.$3,
                    contact: _contact,
                    enabled: !isReadOnly,
                    onContact: _markDirty,
                    company: ofOpportunity
                        ? null
                        : survey.clientId != null
                        ? _SurveyCompany(survey: survey)
                        : _clientPicker(clients.value, isReadOnly),
                  );

                  Widget sheets() => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isReadOnly) _ReadOnlyBanner(status: survey.status),
                      hero(),
                      const SizedBox(height: 16),
                      for (var i = 0; i < groups.length; i++) ...[
                        KeyedSubtree(
                          key: keys[i],
                          child: _SheetCard(
                            index: i,
                            title: titles[i],
                            filled: counts[i].$1,
                            total: counts[i].$2,
                            child: Material(
                              // Material propio: sin él, los ListTile de las
                              // opciones no muestran el toque.
                              type: MaterialType.transparency,
                              child: FichaGrid(
                                maxColumns: context.isCompact ? 1 : 2,
                                children: [
                                  for (final question in groups[i].$2)
                                    _QuestionField(
                                      key: ValueKey(question.id),
                                      question: question,
                                      enabled: !isReadOnly,
                                      error: _errors[question.id],
                                      answered: !isBlank(_answers[question.id]),
                                      initial: _answers[question.id],
                                      surveyId: widget.surveyId,
                                      clientId: _clientId,
                                      onChanged: (value) => _setAnswer(
                                        question: question,
                                        value: value,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ],
                  );

                  void jump(int i) => Scrollable.ensureVisible(
                    keys[i].currentContext!,
                    duration: const Duration(milliseconds: 250),
                    alignment: 0.02,
                  );

                  return Column(
                    children: [
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final rail =
                                box.maxWidth >= 820 && groups.length > 1;
                            final scroll =
                                NotificationListener<ScrollNotification>(
                                  onNotification: (_) {
                                    _trackSection(keys, groups.length);
                                    return false;
                                  },
                                  child: SingleChildScrollView(
                                    padding: const EdgeInsets.fromLTRB(
                                      NereusTokens.spaceMd,
                                      0,
                                      NereusTokens.spaceMd,
                                      NereusTokens.spaceLg,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (!rail && groups.length > 1) ...[
                                          _SectionNav(
                                            titles: titles,
                                            done: [
                                              for (final (_, items) in groups)
                                                _groupDone(items),
                                            ],
                                            onTap: jump,
                                          ),
                                          const SizedBox(height: 12),
                                        ],
                                        sheets(),
                                      ],
                                    ),
                                  ),
                                );
                            if (!rail) return scroll;
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _SectionRail(
                                  titles: titles,
                                  counts: counts,
                                  current: _current,
                                  onTap: jump,
                                ),
                                Expanded(child: scroll),
                              ],
                            );
                          },
                        ),
                      ),
                      _SaveBar(
                        filled: stats.$1,
                        total: stats.$2,
                        requiredOnly: stats.$3,
                        busy: _busy,
                        enabled: !isReadOnly,
                        onSave: () => _submit(survey),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Preguntas seguidas del mismo grupo, en el orden del formulario.
  List<(String?, List<LevantamientoQuestion>)> _groups(
    List<LevantamientoQuestion> questions,
  ) {
    final groups = <(String?, List<LevantamientoQuestion>)>[];
    for (final question in questions) {
      if (groups.isEmpty || groups.last.$1 != question.group) {
        groups.add((question.group, []));
      }
      groups.last.$2.add(question);
    }
    return groups;
  }

  /// (respondidas, total, solo obligatorias) de lo que cuenta para el avance.
  (int, int, bool) _stats(List<LevantamientoQuestion> questions) {
    final requiredOnly = questions.where((q) => q.required).toList();
    final target = requiredOnly.isEmpty ? questions : requiredOnly;
    final filled = target.where((q) => !isBlank(_answers[q.id])).length;
    return (filled, target.length, requiredOnly.isNotEmpty);
  }

  /// La sección está lista cuando respondió todas sus obligatorias; si no
  /// tiene obligatorias, cuando respondió alguna.
  /// (respondidas, total) de la sección, con el mismo criterio que el avance.
  (int, int) _groupCount(List<LevantamientoQuestion> items) {
    final required = items.where((q) => q.required).toList();
    final target = required.isEmpty ? items : required;
    return (
      target.where((q) => !isBlank(_answers[q.id])).length,
      target.length,
    );
  }

  bool _groupDone(List<LevantamientoQuestion> items) {
    final required = items.where((q) => q.required);
    if (required.isNotEmpty) {
      return required.every((q) => !isBlank(_answers[q.id]));
    }
    return items.any((q) => !isBlank(_answers[q.id]));
  }

  void _setAnswer({
    required LevantamientoQuestion question,
    required Object? value,
  }) {
    setState(() {
      _answers[question.id] = value;
      _errors[question.id] = validateAnswer(question, value);
    });
    _markDirty();
  }

  bool _validateAll(List<LevantamientoQuestion> questions) {
    var valid = true;
    setState(() {
      for (final question in questions) {
        final error = validateAnswer(question, _answers[question.id]);
        _errors[question.id] = error;
        if (error != null) valid = false;
      }
    });
    return valid;
  }

  /// Otro punto de captación de la misma oportunidad: crea su levantamiento y
  /// lo abre. Lo ya llenado aquí debe estar guardado.
  Future<void> _addPoint(Levantamiento current) async {
    if (_dirty) {
      showFriendlyError(
        context,
        const ApiError(
          message:
              'Guarda este levantamiento antes de agregar otro punto de '
              'captación.',
        ),
      );
      return;
    }
    try {
      final opportunityId = current.opportunityId ?? '';
      final all = await ref.read(levantamientoRepositoryProvider).list();
      final count = all.where((s) => s.opportunityId == opportunityId).length;
      final base = current.title.split(' · Punto ').first;
      if (!mounted) return;
      final id = await openWithPlantAsk<String>(
        context,
        clientId: current.clientId,
        open: (plantId) => ref
            .read(crmRepositoryProvider)
            .openLevantamiento(
              opportunityId: opportunityId,
              title: '$base · Punto ${count + 1}',
              plantId: plantId,
            ),
      );
      if (id == null) return;
      ref
        ..invalidate(levantamientosProvider)
        ..invalidate(opportunityDetailProvider(opportunityId));
      if (mounted) widget.onOpenSurvey?.call(id);
    } on Object catch (error) {
      if (mounted) showFriendlyError(context, error);
    }
  }

  /// Otra visita al mismo punto: parte de lo último respondido y se guarda
  /// como una respuesta nueva, así queda el historial de pasadas.
  void _startNewPass() {
    setState(() {
      _newPass = true;
      _responseId = null;
    });
    _markDirty();
  }

  Future<void> _submit(Levantamiento survey) async {
    // La empresa del levantamiento manda: el API rechaza cualquier otra.
    final clientId = survey.clientId ?? _clientId;
    final ofOpportunity = (survey.opportunityId ?? '').isNotEmpty;
    if (clientId == null && !ofOpportunity) {
      showFriendlyError(
        context,
        const ApiError(message: 'Elige un cliente para guardar la ficha.'),
      );
      return;
    }
    if (!_validateAll(survey.questions)) {
      showFriendlyError(
        context,
        const ApiError(message: 'Revisa los campos marcados.'),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final repo = ref.read(levantamientoRepositoryProvider);
      final answers = Map<String, Object?>.from(_answers);
      if (_responseId != null) {
        await repo.updateResponse(
          id: _responseId!,
          answers: answers,
          clientId: clientId,
        );
      } else {
        final saved = await repo.submit(
          surveyId: survey.id,
          answers: answers,
          clientId: clientId,
          contact: _contact.text.trim(),
        );
        _responseId = saved.id;
        _passes += 1;
        _newPass = false;
      }
      ref.invalidate(levantamientosProvider);
      ref.invalidate(levantamientoRespuestasProvider);
      // Sin señal quedó en el teléfono: se envía solo al volver la conexión.
      final pending = await repo.pendingCount();
      unawaited(ref.read(levantamientoSyncProvider.notifier).refresh());
      final stored = pending > 0;
      // Con cliente, las respuestas también pasan a su ficha. Un prospecto no
      // tiene ficha todavía: queda guardado en la oportunidad.
      ({int applied})? result;
      if (clientId != null && !stored) {
        final applied = await ref
            .read(fichaRepositoryProvider)
            .applyAnswers(
              clientId: clientId,
              answers: Map<String, Object?>.from(_answers),
            );
        result = (applied: applied.applied);
        ref.invalidate(clientFichaValuesProvider(clientId));
      }
      await _clearDraft();
      if (!mounted) return;
      _dirty = false;
      widget.onDirtyChanged?.call(false);
      showFriendlyOk(
        context,
        stored
            ? 'Guardado en el teléfono. Se enviará solo cuando haya conexión.'
            : result == null
            ? 'Levantamiento guardado en la oportunidad.'
            : result.applied == 0
            ? 'Guardado. Completa al menos un campo para verlo en la ficha.'
            : 'Guardado. ${result.applied} dato${result.applied == 1 ? '' : 's'} en la ficha.',
      );
      if (widget.onSaved != null) {
        widget.onSaved!();
        return;
      }
      // Con empresa vuelve a la tabla, donde ya se puede cotizar.
      context.go(
        survey.clientId == null && clientId != null
            ? '/clients/$clientId'
            : '/levantamientos',
      );
    } on Object catch (error) {
      if (mounted) showFriendlyError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
