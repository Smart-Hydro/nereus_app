import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/kilde_icons.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/async_body.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/core/widgets/page_header.dart';
import 'package:nereus_app/features/crm/domain/quote_share.dart';
import 'package:nereus_app/features/crm/presentation/quote_create_dialog.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/domain/levantamiento_filters.dart';
import 'package:nereus_app/features/fichas/domain/survey_link.dart';
import 'package:nereus_app/features/fichas/presentation/levantamiento_actions.dart';
import 'package:nereus_app/features/fichas/presentation/levantamiento_answers_dialog.dart';
import 'package:nereus_app/features/fichas/presentation/levantamiento_card.dart';
import 'package:nereus_app/features/fichas/presentation/levantamiento_create_dialog.dart';
import 'package:nereus_app/features/fichas/presentation/levantamiento_templates_view.dart';
import 'package:nereus_app/features/fichas/providers/fichas_provider.dart';

enum _View { surveys, templates }

/// Herramienta de terreno: se llena el levantamiento de un prospecto u
/// oportunidad, se cotiza y se sigue. Las plantillas viven en su propia vista.
class LevantamientosScreen extends ConsumerStatefulWidget {
  const LevantamientosScreen({super.key});

  @override
  ConsumerState<LevantamientosScreen> createState() =>
      _LevantamientosScreenState();
}

class _LevantamientosScreenState extends ConsumerState<LevantamientosScreen> {
  _View _view = _View.surveys;

  /// Null mientras la persona no elige: se abre en lo que tiene pendiente.
  LevantamientoStage? _picked;
  var _all = false;
  var _query = '';

  void _reload() {
    ref.invalidate(levantamientoTemplatesProvider);
    ref.invalidate(levantamientosProvider);
    ref.invalidate(levantamientoRespuestasProvider);
  }

  @override
  Widget build(BuildContext context) {
    final templates = ref.watch(levantamientoTemplatesProvider);
    final published = ref.watch(levantamientosProvider);
    final answers =
        ref.watch(levantamientoRespuestasProvider).value ??
        const <LevantamientoRespuesta>[];
    final plantillas = templates.value ?? const <LevantamientoTemplate>[];
    final rows = published.value ?? const <Levantamiento>[];
    final canCreate = plantillas.isNotEmpty;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          PageHeader(
            title: 'Levantamientos',
            subtitle:
                'Visita de terreno a un prospecto u oportunidad: llénala, '
                'cotiza y sigue.',
            actions: [
              FilledButton.icon(
                onPressed: canCreate
                    ? () => startLevantamiento(context, templates: plantillas)
                    : null,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Nuevo levantamiento'),
              ),
            ],
          ),
          Expanded(
            child: AsyncBody(
              isLoading: templates.isLoading || published.isLoading,
              hasError: templates.hasError || published.hasError,
              isEmpty: !templates.hasValue || !published.hasValue,
              onRetry: _reload,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  NereusTokens.spaceMd,
                  0,
                  NereusTokens.spaceMd,
                  NereusTokens.spaceLg,
                ),
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text('Levantamientos (${rows.length})'),
                        selected: _view == _View.surveys,
                        onSelected: (_) =>
                            setState(() => _view = _View.surveys),
                      ),
                      ChoiceChip(
                        label: Text('Plantillas (${plantillas.length})'),
                        selected: _view == _View.templates,
                        onSelected: (_) =>
                            setState(() => _view = _View.templates),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (_view == _View.templates)
                    LevantamientoTemplatesView(templates: plantillas)
                  else
                    _SurveysView(
                      rows: rows,
                      answers: answers,
                      canCreate: canCreate,
                      stage: _all ? null : (_picked ?? firstActiveStage(rows)),
                      query: _query,
                      onStage: (stage) => setState(() {
                        _picked = stage;
                        _all = stage == null;
                      }),
                      onQuery: (value) => setState(() => _query = value),
                      onCreate: () =>
                          startLevantamiento(context, templates: plantillas),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SurveysView extends ConsumerWidget {
  const _SurveysView({
    required this.rows,
    required this.answers,
    required this.canCreate,
    required this.stage,
    required this.query,
    required this.onStage,
    required this.onQuery,
    required this.onCreate,
  });

  final List<Levantamiento> rows;
  final List<LevantamientoRespuesta> answers;
  final bool canCreate;
  final LevantamientoStage? stage;
  final String query;
  final ValueChanged<LevantamientoStage?> onStage;
  final ValueChanged<String> onQuery;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demo = ref.watch(dataModeProvider) == NereusDataMode.fixture;
    final contacts = contactsBySurvey(answers);
    int count(LevantamientoStage s) =>
        rows.where((row) => levantamientoStageOf(row) == s).length;
    final shown = [
      for (final row in rows)
        if ((stage == null || levantamientoStageOf(row) == stage) &&
            levantamientoMatches(row, query, contact: contacts[row.id]))
          row,
    ];
    final wide = MediaQuery.sizeOf(context).width >= 1100;

    Future<void> onMenu(Levantamiento row, LevantamientoMenu item) async {
      switch (item) {
        case LevantamientoMenu.open:
          context.go('/levantamientos/fill/${row.id}');
        case LevantamientoMenu.answers:
          await showLevantamientoAnswers(
            context,
            row: row,
            answers: [
              for (final a in answers)
                if (a.surveyId == row.id) a,
            ],
          );
        case LevantamientoMenu.opportunity:
          context.go('/pipeline/${row.opportunityId}');
        case LevantamientoMenu.copyLink:
          await copyLevantamientoLink(context, row, demo: demo);
        case LevantamientoMenu.preview:
          context.go(levantamientoSharePath(row.slug ?? '', demo: demo));
        case LevantamientoMenu.edit:
          context.go('/levantamientos/editar/${row.id}');
        case LevantamientoMenu.delete:
          await deleteLevantamiento(context, ref, row);
      }
    }

    VoidCallback primary(Levantamiento row) => switch (levantamientoStageOf(
      row,
    )) {
      LevantamientoStage.toFill || LevantamientoStage.unassigned =>
        () => context.go('/levantamientos/fill/${row.id}'),
      LevantamientoStage.ready => () => showQuoteCreateDialog(
        context,
        ref,
        survey: row,
      ),
      LevantamientoStage.quoted => () => context.go(
        quoteSharePath(row.quotationId!, demo: demo),
      ),
    };

    Widget card(Levantamiento row) => LevantamientoCard(
      key: ValueKey('lev-${row.id}'),
      row: row,
      contact: contacts[row.id],
      onPrimary: primary(row),
      onMenu: (item) => onMenu(row, item),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          onChanged: onQuery,
          decoration: const InputDecoration(
            prefixIcon: Icon(KildeIcons.search, size: 18),
            hintText: 'Buscar por empresa, planta o contacto…',
            isDense: true,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: Text('Todos (${rows.length})'),
              selected: stage == null,
              onSelected: (_) => onStage(null),
            ),
            for (final s in LevantamientoStage.values)
              if (s != LevantamientoStage.unassigned || count(s) > 0)
                ChoiceChip(
                  label: Text('${s.label} (${count(s)})'),
                  selected: stage == s,
                  onSelected: (_) => onStage(s),
                ),
          ],
        ),
        if (stage == LevantamientoStage.unassigned)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              'Son levantamientos antiguos sin empresa. Ábrelos para '
              'completarlos o bórralos si ya no sirven.',
              style: TextStyle(
                color: NereusTokens.text(context).withValues(alpha: 0.72),
                fontSize: 13,
              ),
            ),
          ),
        const SizedBox(height: 14),
        if (shown.isEmpty)
          _Empty(
            hasRows: rows.isNotEmpty,
            canCreate: canCreate,
            onCreate: onCreate,
          )
        else if (wide)
          LayoutBuilder(
            builder: (context, box) {
              final width = (box.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final row in shown)
                    SizedBox(width: width, child: card(row)),
                ],
              );
            },
          )
        else
          for (final row in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: card(row),
            ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({
    required this.hasRows,
    required this.canCreate,
    required this.onCreate,
  });

  final bool hasRows;
  final bool canCreate;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final ink = NereusTokens.text(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: NereusTokens.hairline(context)),
      ),
      child: Column(
        children: [
          Icon(Icons.assignment_outlined, size: 34, color: ink),
          const SizedBox(height: 10),
          Text(
            hasRows
                ? 'Nada coincide con este filtro.'
                : 'Aún no hay levantamientos.',
            style: TextStyle(
              color: ink,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            hasRows
                ? 'Prueba con otra etapa o cambia la búsqueda.'
                : 'Crea uno desde una plantilla: eliges la empresa y la '
                      'planta, lo llenas en terreno y desde ahí cotizas.',
            textAlign: TextAlign.center,
            style: TextStyle(color: ink.withValues(alpha: 0.72)),
          ),
          if (!hasRows && canCreate) ...[
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Nuevo levantamiento'),
            ),
          ],
        ],
      ),
    );
  }
}
