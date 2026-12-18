import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/fichas/domain/ficha_mapping.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';

enum DealSurveyState { none, pending, done }

/// Cómo va el levantamiento de una oportunidad, para la tarjeta del Pipeline.
class DealSurveyProgress {
  const DealSurveyProgress(
    this.state, [
    this.percent = 0,
    this.done = 0,
    this.total = 1,
  ]);

  final DealSurveyState state;

  /// Levantamientos completos y los que pide la oportunidad (uno por punto de
  /// captación).
  final int done;
  final int total;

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
  final total = deal.pointsCount > 1 ? deal.pointsCount : 1;
  final id = deal.surveyId ?? '';
  final mine = [
    for (final s in surveys)
      if (s.opportunityId == deal.id || (id.isNotEmpty && s.id == id)) s,
  ];
  final done = mine.where((s) => s.isCompleted).length;
  if (id.isEmpty && mine.isEmpty) {
    return const DealSurveyProgress(DealSurveyState.none);
  }
  if (mine.isEmpty) {
    return DealSurveyProgress(DealSurveyState.pending, 0, 0, total);
  }
  if (done >= total) {
    return DealSurveyProgress(DealSurveyState.done, 100, done, total);
  }
  // El avance en curso es el del levantamiento que se está llenando.
  final open = mine.where((s) => !s.isCompleted).lastOrNull;
  var percent = 0;
  if (open != null) {
    final answered =
        [
          for (final r in responses)
            if (r.surveyId == open.id) r,
        ]..sort(
          (a, b) => (a.createdAt ?? DateTime(0)).compareTo(
            b.createdAt ?? DateTime(0),
          ),
        );
    final answers = answered.lastOrNull?.answers ?? const <String, Object?>{};
    final count = open.questions.length;
    final filled = open.questions.where((q) => !isBlank(answers[q.id])).length;
    percent = count == 0 ? 0 : (filled * 100 / count).round();
  }
  return DealSurveyProgress(DealSurveyState.pending, percent, done, total);
}
