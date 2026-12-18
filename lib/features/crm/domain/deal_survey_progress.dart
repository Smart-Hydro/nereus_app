import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/fichas/domain/ficha_mapping.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';

enum DealSurveyState { none, pending, done }

/// Cómo va el levantamiento de una oportunidad, para la tarjeta del Pipeline.
class DealSurveyProgress {
  const DealSurveyProgress(this.state, [this.percent = 0]);

  final DealSurveyState state;

  /// Preguntas respondidas sobre el total, de 0 a 100.
  final int percent;
}

/// Sin levantamiento, por completar (con su avance) o completado.
/// Si el levantamiento aún no se encuentra en [surveys] (cargando), se
/// considera por completar sin porcentaje.
DealSurveyProgress dealSurveyProgress(
  OpportunityItem deal,
  List<Levantamiento> surveys,
  List<LevantamientoRespuesta> responses,
) {
  final id = deal.surveyId ?? '';
  if (id.isEmpty) return const DealSurveyProgress(DealSurveyState.none);
  final survey = surveys.where((s) => s.id == id).firstOrNull;
  if (survey == null) return const DealSurveyProgress(DealSurveyState.pending);
  if (survey.isCompleted) {
    return const DealSurveyProgress(DealSurveyState.done, 100);
  }
  final mine =
      [
        for (final r in responses)
          if (r.surveyId == id) r,
      ]..sort(
        (a, b) =>
            (a.createdAt ?? DateTime(0)).compareTo(b.createdAt ?? DateTime(0)),
      );
  final answers = mine.lastOrNull?.answers ?? const <String, Object?>{};
  final total = survey.questions.length;
  final filled = survey.questions.where((q) => !isBlank(answers[q.id])).length;
  final percent = total == 0 ? 0 : (filled * 100 / total).round();
  return DealSurveyProgress(DealSurveyState.pending, percent);
}
