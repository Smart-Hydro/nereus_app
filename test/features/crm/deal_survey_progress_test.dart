import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/deal_survey_progress.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';

void main() {
  const questions = [
    LevantamientoQuestion(id: 'a', label: 'A'),
    LevantamientoQuestion(id: 'b', label: 'B'),
    LevantamientoQuestion(id: 'c', label: 'C'),
    LevantamientoQuestion(id: 'd', label: 'D'),
  ];
  const deal = OpportunityItem(id: 'o', title: 'x', surveyId: 's1');

  test('sin levantamiento', () {
    final p = dealSurveyProgress(
      const OpportunityItem(id: 'o', title: 'x'),
      const [],
      const [],
    );
    expect(p.state, DealSurveyState.none);
  });

  test('por completar muestra el avance de la última respuesta', () {
    const survey = Levantamiento(id: 's1', title: 'L', questions: questions);
    final p = dealSurveyProgress(
      deal,
      const [survey],
      [
        const LevantamientoRespuesta(
          id: 'r',
          surveyId: 's1',
          answers: {'a': 'x', 'b': 3, 'c': ''},
        ),
      ],
    );
    expect(p.state, DealSurveyState.pending);
    expect(p.percent, 50);
  });

  test('sin respuestas va en 0% y completo es listo', () {
    const open = Levantamiento(id: 's1', title: 'L', questions: questions);
    expect(dealSurveyProgress(deal, const [open], const []).percent, 0);
    const done = Levantamiento(
      id: 's1',
      title: 'L',
      questions: questions,
      isCompleted: true,
    );
    expect(
      dealSurveyProgress(deal, const [done], const []).state,
      DealSurveyState.done,
    );
  });

  test('mientras carga la lista cuenta como por completar', () {
    expect(
      dealSurveyProgress(deal, const [], const []).state,
      DealSurveyState.pending,
    );
  });

  test('con varios puntos se cuentan los levantamientos completos', () {
    const deal = OpportunityItem(id: 'o', title: 'x', pointsCount: 3);
    Levantamiento survey(String id, bool done) =>
        Levantamiento(id: id, title: id, isCompleted: done, opportunityId: 'o');
    final partial = dealSurveyProgress(
      deal,
      [survey('a', true), survey('b', false)],
      const [],
    );
    expect(partial.state, DealSurveyState.pending);
    expect(partial.done, 1);
    expect(partial.total, 3);
    final all = dealSurveyProgress(
      deal,
      [survey('a', true), survey('b', true), survey('c', true)],
      const [],
    );
    expect(all.state, DealSurveyState.done);
    expect(all.done, 3);
  });
}
