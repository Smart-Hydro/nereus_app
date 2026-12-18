import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/providers/fichas_provider.dart';

/// Respuestas de un levantamiento, con la pregunta al lado de cada dato.
Future<void> showLevantamientoAnswers(
  BuildContext context, {
  required Levantamiento row,
  required List<LevantamientoRespuesta> answers,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => _AnswersDialog(row: row, answers: answers),
  );
}

String _labelOf(Map<String, String> labels, String key) => labels[key] ?? key;

String _valueText(Object? value) {
  if (value == null) return '';
  if (value is Iterable) return value.map((item) => '$item').join(', ');
  if (value is bool) return value ? 'Sí' : 'No';
  return '$value'.trim();
}

class _AnswersDialog extends ConsumerWidget {
  const _AnswersDialog({required this.row, required this.answers});

  final Levantamiento row;
  final List<LevantamientoRespuesta> answers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(levantamientoDetailProvider(row.id));
    final questions =
        detail.value?.questions ?? const <LevantamientoQuestion>[];
    final labels = <String, String>{
      for (final question in questions) question.id: question.label,
    };
    final ink = NereusTokens.text(context);
    final muted = ink.withValues(alpha: 0.7);
    return AlertDialog(
      title: Text(row.title),
      content: SizedBox(
        width: 480,
        child: answers.isEmpty
            ? const Text('Todavía no hay respuestas guardadas.')
            : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final answer in answers) ...[
                      Text(
                        [
                          if (answer.contact != null) answer.contact!,
                          if (answer.createdAt != null)
                            NereusFormat.dateTime(answer.createdAt),
                        ].join(' · '),
                        style: TextStyle(
                          color: muted,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      for (final MapEntry<String, Object?> entry
                          in answer.answers.entries)
                        if (_valueText(entry.value).isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _labelOf(labels, entry.key),
                                  style: TextStyle(color: muted, fontSize: 12),
                                ),
                                Text(
                                  _valueText(entry.value),
                                  style: TextStyle(
                                    color: ink,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      const Divider(height: 24),
                    ],
                  ],
                ),
              ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}
