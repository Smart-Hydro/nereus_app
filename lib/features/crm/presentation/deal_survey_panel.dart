import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/theme/kilde_icons.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/presentation/deal_to_quote.dart';
import 'package:nereus_app/features/crm/presentation/opportunity_survey_panel.dart';
import 'package:nereus_app/features/crm/presentation/survey_plant_ask.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/presentation/levantamiento_pdf_action.dart';
import 'package:nereus_app/features/fichas/providers/fichas_provider.dart';

/// El levantamiento de la oportunidad, ficha a ficha: registrarlo (nuevo o uno
/// que ya existe), ver cómo va y abrir su formulario.
class DealSurveyPanel extends ConsumerWidget {
  const DealSurveyPanel({
    super.key,
    required this.deal,
    required this.canWrite,
    required this.onChanged,
  });

  final OpportunityItem deal;
  final bool canWrite;
  final Future<void> Function() onChanged;

  Future<void> _open(BuildContext context, String surveyId) async {
    await showOpportunitySurvey(
      context,
      surveyId: surveyId,
      clientId: deal.clientId,
    );
    await onChanged();
  }

  Future<void> _register(
    BuildContext context,
    WidgetRef ref, {
    int number = 1,
  }) async {
    try {
      final id = await openWithPlantAsk<String>(
        context,
        clientId: deal.clientId,
        open: (plantId) => ref
            .read(crmRepositoryProvider)
            .openLevantamiento(
              opportunityId: deal.id,
              title: number <= 1
                  ? 'Levantamiento ${deal.title}'
                  : 'Levantamiento ${deal.title} · Punto $number',
              plantId: plantId,
            ),
      );
      if (id == null) return;
      ref.invalidate(levantamientosProvider);
      await onChanged();
      if (context.mounted) await _open(context, id);
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _link(BuildContext context, WidgetRef ref) async {
    final all = await ref.read(levantamientoRepositoryProvider).list();
    final candidates = [
      for (final s in all)
        if ((s.opportunityId ?? '').isEmpty) s,
    ];
    if (!context.mounted) return;
    final picked = await showDialog<Levantamiento>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Elegir un levantamiento existente'),
        children: [
          if (candidates.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No hay levantamientos sueltos para vincular.',
              ),
            ),
          for (final s in candidates)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, s),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s.title),
                subtitle: Text(
                  [
                    if (s.createdAt != null) NereusFormat.date(s.createdAt),
                    if (s.isCompleted) 'Completo' else 'Por completar',
                  ].join(' · '),
                ),
              ),
            ),
        ],
      ),
    );
    if (picked == null || !context.mounted) return;
    try {
      await ref
          .read(crmRepositoryProvider)
          .linkLevantamiento(surveyId: picked.id, opportunityId: deal.id);
      ref.invalidate(levantamientosProvider);
      await onChanged();
      if (context.mounted) await _open(context, picked.id);
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  /// Visita de levantamiento agendada: la pendiente más próxima o, si ya
  /// pasaron todas, la última.
  FollowUpItem? _scheduledVisit(WidgetRef ref) {
    final items =
        ref.watch(opportunityActivitiesProvider(deal.id)).value ?? const [];
    final visits = [
      for (final a in items)
        if (a.activityType == 'VISIT' && a.scheduledAt != null) a,
    ]..sort((a, b) => a.scheduledAt!.compareTo(b.scheduledAt!));
    final pending = visits.where((v) => !v.isCompleted);
    return pending.firstOrNull ?? visits.lastOrNull;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tone = NereusTokens.readable(context, NereusTokens.hydroBlue);
    final muted = NereusTokens.text(context).withValues(alpha: 0.7);
    final all = ref.watch(levantamientosProvider).value ?? const [];
    // Del primero al último, para que «Punto 1» vaya arriba.
    final surveys = surveysOfDeal(deal, all)
      ..sort(
        (a, b) => (a.createdAt ?? DateTime(0)).compareTo(
          b.createdAt ?? DateTime(0),
        ),
      );
    final responses =
        ref.watch(levantamientoRespuestasProvider).value ?? const [];
    final has = surveys.isNotEmpty || (deal.surveyId ?? '').isNotEmpty;
    final total = requiredSurveys(deal);
    final done = completedSurveyCount(deal, all);
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(KildeIcons.survey, size: 20, color: tone),
              ),
              const SizedBox(width: 10),
              Text(
                surveys.length > 1 || total > 1
                    ? 'Levantamientos'
                    : 'Levantamiento',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (has && total > 1) ...[
                const SizedBox(width: 10),
                _Count(done: done, total: total),
              ],
            ],
          ),
          const SizedBox(height: 12),
          _VisitRow(visit: _scheduledVisit(ref)),
          if (!has) ...[
            Text(
              total > 1
                  ? 'Esta oportunidad tiene $total puntos de captación: se '
                        'registra un levantamiento por cada uno. Empieza por '
                        'el primero o elige uno que ya exista.'
                  : 'Todavía no se registra el levantamiento de esta '
                        'oportunidad. Regístralo para llenar el formulario en '
                        'terreno, o elige uno que ya exista.',
              style: TextStyle(color: muted, height: 1.4),
            ),
            if (canWrite) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () => _register(context, ref),
                    icon: const Icon(KildeIcons.newQuote, size: 16),
                    label: const Text('Registrar levantamiento'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _link(context, ref),
                    icon: const Icon(Icons.link, size: 16),
                    label: const Text('Elegir uno existente'),
                  ),
                ],
              ),
            ],
          ] else ...[
            if (deal.requiresSurvey && done < total)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  total > 1
                      ? 'Faltan ${total - done} de $total levantamientos '
                            'completos para poder cotizar.'
                      : 'Completa el levantamiento para poder cotizar.',
                  style: TextStyle(color: muted, height: 1.4),
                ),
              ),
            if (surveys.isEmpty)
              _SurveyRow(
                deal: deal,
                surveyId: deal.surveyId!,
                title: 'Levantamiento · Punto 1',
                number: 1,
                done: false,
                onOpen: () => _open(context, deal.surveyId!),
              ),
            for (var i = 0; i < surveys.length; i++)
              _SurveyRow(
                deal: deal,
                surveyId: surveys[i].id,
                title: 'Levantamiento · Punto ${i + 1}',
                number: i + 1,
                pointName: _pointName(surveys[i].id, responses),
                done: surveys[i].isCompleted,
                created: surveys[i].createdAt,
                onOpen: () => _open(context, surveys[i].id),
              ),
            if (canWrite) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _register(
                      context,
                      ref,
                      number: surveys.length + 1,
                    ),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Agregar otro punto de captación'),
                  ),
                  TextButton.icon(
                    onPressed: () => _link(context, ref),
                    icon: const Icon(Icons.link, size: 16),
                    label: const Text('Elegir uno existente'),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Nombre del punto de captación: la respuesta «Nombre del punto de captación»
/// de la última pasada del levantamiento. Null si aún no se escribe.
String? _pointName(String surveyId, List<LevantamientoRespuesta> responses) {
  final mine =
      [
        for (final r in responses)
          if (r.surveyId == surveyId) r,
      ]..sort(
        (a, b) =>
            (a.createdAt ?? DateTime(0)).compareTo(b.createdAt ?? DateTime(0)),
      );
  final name = '${mine.lastOrNull?.answers['pozo'] ?? ''}'.trim();
  return name.isEmpty ? null : name;
}

/// Un levantamiento de la oportunidad (un punto de captación).
class _SurveyRow extends StatelessWidget {
  const _SurveyRow({
    required this.deal,
    required this.surveyId,
    required this.title,
    required this.done,
    required this.onOpen,
    required this.number,
    this.created,
    this.pointName,
  });

  final OpportunityItem deal;
  final String surveyId;
  final String title;
  final int number;
  final bool done;
  final DateTime? created;
  final String? pointName;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final muted = NereusTokens.text(context).withValues(alpha: 0.7);
    final accent = done ? NereusTokens.emerald : NereusTokens.amber;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: NereusTokens.text(context).withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: NereusTokens.hairline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$number',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: NereusTokens.readable(context, accent),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pointName ?? 'Punto de captación sin nombre',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: pointName == null
                            ? FontWeight.w500
                            : FontWeight.w800,
                        color: pointName == null ? muted : null,
                      ),
                    ),
                    Text(
                      [
                        title,
                        if (created != null)
                          'creado ${NereusFormat.date(created)}',
                      ].join(' · '),
                      style: TextStyle(color: muted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _State(done: done),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.assignment_outlined, size: 16),
                label: Text(done ? 'Ver formulario' : 'Abrir formulario'),
              ),
              LevantamientoPdfButton(
                surveyId: surveyId,
                opportunityTitle: deal.title,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "2 de 5 puntos": avance de los levantamientos de la oportunidad.
class _Count extends StatelessWidget {
  const _Count({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final complete = done >= total;
    final color = complete ? NereusTokens.emerald : NereusTokens.amber;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$done de $total puntos',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: NereusTokens.readable(context, color),
        ),
      ),
    );
  }
}

/// "Visita programada: 18-12-2026 10:00 · Responsable".
class _VisitRow extends StatelessWidget {
  const _VisitRow({required this.visit});

  final FollowUpItem? visit;

  @override
  Widget build(BuildContext context) {
    final v = visit;
    if (v == null) return const SizedBox.shrink();
    final done = v.isCompleted;
    final late = !done && v.scheduledAt!.isBefore(DateTime.now());
    final color = done
        ? NereusTokens.emerald
        : late
        ? NereusTokens.danger
        : NereusTokens.hydroBlue;
    final tone = NereusTokens.readable(context, color);
    final who = (v.assignedToName ?? '').isEmpty
        ? ''
        : ' · ${v.assignedToName}';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.event_outlined, size: 18, color: tone),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${done
                  ? 'Visita realizada'
                  : late
                  ? 'Visita vencida'
                  : 'Visita programada'}: '
              '${NereusFormat.dateTime(v.scheduledAt!.toIso8601String())}$who',
              style: TextStyle(color: tone, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _State extends StatelessWidget {
  const _State({required this.done});

  final bool done;

  @override
  Widget build(BuildContext context) {
    final color = done ? NereusTokens.emerald : NereusTokens.amber;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        done ? 'Completo' : 'Por completar',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: NereusTokens.readable(context, color),
        ),
      ),
    );
  }
}
