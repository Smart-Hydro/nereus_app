import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/pipeline_fields.dart';
import 'package:nereus_app/features/crm/presentation/deal_to_quote.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';

void main() {
  const stages = [
    OpportunityStageItem(id: 'a', name: 'Prospección', order: 1),
    OpportunityStageItem(id: 'b', name: 'Levantamiento', order: 2),
    OpportunityStageItem(id: 'c', name: 'Cotización', order: 3),
    OpportunityStageItem(id: 'd', name: 'Negociación/Cierre', order: 4),
    OpportunityStageItem(
      id: 'e',
      name: 'Ganada',
      order: 5,
      isClosed: true,
      isWon: true,
    ),
    OpportunityStageItem(id: 'f', name: 'Perdida', order: 6, isClosed: true),
  ];
  const deal = OpportunityItem(
    id: 'o',
    title: 'x',
    stageId: 'b',
    surveyId: 's1',
  );

  test('Cotización es el destino solo desde etapas anteriores', () {
    expect(quoteTargetStage(stages, deal)?.id, 'c');
    expect(
      quoteTargetStage(
        stages,
        const OpportunityItem(id: 'o', title: 'x', stageId: 'd'),
      ),
      isNull,
    );
  });

  test('cotizar o avanzar exige levantamiento; perder no', () {
    expect(movingToQuoteOrBeyond(stages, 'c'), isTrue);
    expect(movingToQuoteOrBeyond(stages, 'd'), isTrue);
    expect(movingToQuoteOrBeyond(stages, 'e'), isTrue);
    expect(movingToQuoteOrBeyond(stages, 'b'), isFalse);
    expect(movingToQuoteOrBeyond(stages, 'f'), isFalse);
  });

  test('solo cuenta el levantamiento completo de la oportunidad', () {
    const done = Levantamiento(id: 's1', title: 'L', isCompleted: true);
    const open = Levantamiento(id: 's1', title: 'L');
    expect(completedSurveyOf(deal, [done])?.id, 's1');
    expect(completedSurveyOf(deal, [open]), isNull);
    expect(completedSurveyOf(deal, const []), isNull);
    expect(
      completedSurveyOf(
        const OpportunityItem(id: 'o', title: 'x'),
        [done],
      ),
      isNull,
    );
  });

  test('una oportunidad que no exige levantamiento puede cotizar sin él', () {
    const free = OpportunityItem(id: 'o', title: 'x', requiresSurvey: false);
    expect(surveyMissing(free, const []), isFalse);
    expect(surveyMissing(deal, const []), isTrue);
    expect(
      surveyMissing(
        deal,
        const [Levantamiento(id: 's1', title: 'L', isCompleted: true)],
      ),
      isFalse,
    );
    expect(OpportunityItem.fromJson(const {'id': 'a'}).requiresSurvey, isTrue);
    expect(
      OpportunityItem.fromJson(const {'id': 'a', 'requires_survey': false})
          .requiresSurvey,
      isFalse,
    );
    expect(
      const OpportunityExtras(requiresSurvey: false)
          .toBody()['requires_survey'],
      isFalse,
    );
  });
}
