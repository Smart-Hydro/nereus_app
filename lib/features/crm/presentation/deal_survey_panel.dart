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
import 'package:nereus_app/features/crm/presentation/opportunity_survey_panel.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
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

  Future<void> _register(BuildContext context, WidgetRef ref) async {
    try {
      final id = await ref
          .read(crmRepositoryProvider)
          .openLevantamiento(
            opportunityId: deal.id,
            title: 'Levantamiento ${deal.title}',
          );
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
        if ((s.opportunityId ?? '').isEmpty &&
            (s.clientId == null || s.clientId == deal.clientId))
          s,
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
                'No hay levantamientos sin oportunidad para esta empresa.',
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
                    ?s.clientName,
                    if (s.createdAt != null) NereusFormat.date(s.createdAt),
                    s.isCompleted ? 'Completo' : 'Por completar',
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tone = NereusTokens.readable(context, NereusTokens.hydroBlue);
    final muted = NereusTokens.text(context).withValues(alpha: 0.7);
    final surveyId = deal.surveyId ?? '';
    final has = surveyId.isNotEmpty;
    final survey = has
        ? ref
              .watch(levantamientosProvider)
              .value
              ?.where((s) => s.id == surveyId)
              .firstOrNull
        : null;
    final done = survey?.isCompleted ?? false;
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
                'Levantamiento',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (has) ...[
                const SizedBox(width: 10),
                _State(done: done),
              ],
            ],
          ),
          const SizedBox(height: 12),
          if (!has) ...[
            Text(
              'Todavía no se registra el levantamiento de esta oportunidad. '
              'Regístralo para llenar el formulario en terreno, o elige uno '
              'que ya exista.',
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
            Text(
              survey?.title ?? 'Levantamiento ${deal.title}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            if (survey != null)
              Text(
                [
                  ?survey.clientName,
                  if (survey.createdAt != null)
                    'creado ${NereusFormat.date(survey.createdAt)}',
                ].join(' · '),
                style: TextStyle(color: muted, fontSize: 12.5),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _open(context, surveyId),
              icon: const Icon(Icons.assignment_outlined, size: 16),
              label: Text(done ? 'Ver formulario' : 'Abrir formulario'),
            ),
          ],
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
