import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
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
import 'package:nereus_app/features/fichas/domain/ficha_mapping.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/presentation/ficha_ui.dart';
import 'package:nereus_app/features/fichas/providers/fichas_provider.dart';

part 'levantamiento_fill_widgets.dart';

class LevantamientoFillScreen extends ConsumerStatefulWidget {
  const LevantamientoFillScreen({
    super.key,
    required this.surveyId,
    this.clientId,
    this.onSaved,
    this.onDirtyChanged,
  });

  final String surveyId;
  final String? clientId;

  /// Si se pasa, se llama en vez de navegar tras guardar (uso embebido).
  final VoidCallback? onSaved;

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
  bool _busy = false;
  bool _dirty = false;

  void _markDirty() {
    if (_dirty) return;
    _dirty = true;
    widget.onDirtyChanged?.call(true);
  }

  @override
  void initState() {
    super.initState();
    _clientId = widget.clientId;
  }

  @override
  void dispose() {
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
            subtitle: (detail.value?.opportunityId ?? '').isNotEmpty
                ? 'Llénalo en terreno. Queda guardado en la oportunidad.'
                : 'Llénalo en terreno. Lo que respondas se guarda en la ficha '
                      'del cliente.',
          ),
          Expanded(
            child: AsyncBody(
              isLoading: detail.isLoading,
              hasError: detail.hasError,
              isEmpty: detail.value == null,
              onRetry: () =>
                  ref.invalidate(levantamientoDetailProvider(widget.surveyId)),
              emptyMessage: 'No encontramos este formulario.',
              child: Builder(
                builder: (context) {
                  final survey = detail.value!;
                  final isReadOnly = survey.status.toUpperCase() != 'ACTIVE';
                  final questions = survey.questions;
                  final groups = _groups(questions);
                  final keys = [for (final _ in groups) GlobalKey()];
                  final stats = _stats(questions);
                  return Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(
                            NereusTokens.spaceMd,
                            0,
                            NereusTokens.spaceMd,
                            NereusTokens.spaceLg,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (isReadOnly)
                                _ReadOnlyBanner(status: survey.status),
                              GlassCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Un levantamiento de una oportunidad no pide
                                    // cliente: puede ser de un prospecto y el
                                    // cliente sale de la oportunidad.
                                    if ((survey.opportunityId ?? '').isNotEmpty)
                                      const SizedBox.shrink()
                                    else
                                      survey.clientId != null
                                          ? _SurveyCompany(survey: survey)
                                          : SelectField<String>(
                                              label: 'Cliente *',
                                              value: _clientId,
                                              items: [
                                                for (final client
                                                    in clients.value ??
                                                        const <ClientItem>[])
                                                  client.id,
                                              ],
                                              itemLabel: (id) {
                                                final match =
                                                    (clients.value ??
                                                            const <
                                                              ClientItem
                                                            >[])
                                                        .where(
                                                          (c) => c.id == id,
                                                        );
                                                if (match.isEmpty) {
                                                  return 'Cliente';
                                                }
                                                final client = match.first;
                                                final code = client.clientCode;
                                                return code == null ||
                                                        code.isEmpty
                                                    ? client.name
                                                    : '${client.name} · $code';
                                              },
                                              onChanged: isReadOnly
                                                  ? null
                                                  : (value) {
                                                      setState(
                                                        () => _clientId = value,
                                                      );
                                                      _markDirty();
                                                    },
                                            ),
                                    if ((survey.opportunityId ?? '').isEmpty)
                                      const SizedBox(height: 12),
                                    TextField(
                                      controller: _contact,
                                      enabled: !isReadOnly,
                                      onChanged: (_) => _markDirty(),
                                      maxLength: 200,
                                      decoration: const InputDecoration(
                                        labelText:
                                            'Contacto en terreno (opcional)',
                                        counterText: '',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (groups.length > 1) ...[
                                const SizedBox(height: 12),
                                _SectionNav(
                                  titles: [
                                    for (final (title, _) in groups)
                                      title ?? 'General',
                                  ],
                                  done: [
                                    for (final (_, items) in groups)
                                      _groupDone(items),
                                  ],
                                  onTap: (i) => Scrollable.ensureVisible(
                                    keys[i].currentContext!,
                                    duration: const Duration(
                                      milliseconds: 250,
                                    ),
                                    alignment: 0.02,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              for (var i = 0; i < groups.length; i++) ...[
                                KeyedSubtree(
                                  key: keys[i],
                                  child: Padding(
                                    padding: const EdgeInsets.only(
                                      top: 8,
                                      bottom: 8,
                                    ),
                                    child: Text(
                                      groups[i].$1 ?? 'Preguntas',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                  ),
                                ),
                                GlassCard(
                                  // Material propio: sin él, los ListTile de
                                  // las opciones no muestran el toque.
                                  child: Material(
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
                                            onChanged: (value) => _setAnswer(
                                              question: question,
                                              value: value,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],
                            ],
                          ),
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
      await ref
          .read(levantamientoRepositoryProvider)
          .submit(
            surveyId: survey.id,
            answers: Map<String, Object?>.from(_answers),
            clientId: clientId,
            contact: _contact.text.trim(),
          );
      ref.invalidate(levantamientosProvider);
      ref.invalidate(levantamientoRespuestasProvider);
      // Con cliente, las respuestas también pasan a su ficha. Un prospecto no
      // tiene ficha todavía: queda guardado en la oportunidad.
      ({int applied})? result;
      if (clientId != null) {
        final applied = await ref
            .read(fichaRepositoryProvider)
            .applyAnswers(
              clientId: clientId,
              answers: Map<String, Object?>.from(_answers),
            );
        result = (applied: applied.applied);
        ref.invalidate(clientFichaValuesProvider(clientId));
      }
      if (!mounted) return;
      _dirty = false;
      widget.onDirtyChanged?.call(false);
      showFriendlyOk(
        context,
        result == null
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
