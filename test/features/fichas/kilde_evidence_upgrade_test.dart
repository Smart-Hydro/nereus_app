import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/domain/kilde_form.dart';

void main() {
  final old = kildeFormQuestions
      .where((q) => !kildeEvidenceQuestions.any((e) => e.id == q.id))
      .toList();

  test('un levantamiento Kilde antiguo recibe las preguntas de evidencia', () {
    final upgraded = withKildeEvidence(old);
    expect(upgraded, isNotNull);
    expect(upgraded!.length, old.length + kildeEvidenceQuestions.length);
    expect(
      upgraded.where((q) => q.type == LevantamientoQuestionType.image),
      isNotEmpty,
    );
  });

  test('no se repite si ya las tiene ni toca otros formularios', () {
    expect(withKildeEvidence(kildeFormQuestions), isNull);
    expect(
      withKildeEvidence(const [
        LevantamientoQuestion(
          id: 'x',
          label: 'Otra',
          type: LevantamientoQuestionType.text,
        ),
      ]),
      isNull,
    );
  });
}
