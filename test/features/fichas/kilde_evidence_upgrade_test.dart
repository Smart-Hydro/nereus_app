import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/domain/kilde_form.dart';

void main() {
  final base = kildeFormQuestions.where((q) => q.id != 'evidencias').toList();

  LevantamientoQuestion legacy(String id) => LevantamientoQuestion(
    id: id,
    label: id,
    type: LevantamientoQuestionType.image,
  );

  test('un levantamiento Kilde antiguo recibe el espacio libre', () {
    final upgraded = withKildeEvidence(base);
    expect(upgraded, isNotNull);
    expect(upgraded!.length, base.length + 1);
    expect(upgraded.last.id, 'evidencias');
    expect(upgraded.last.type, LevantamientoQuestionType.file);
  });

  test('reemplaza las preguntas de evidencia de la primera versión', () {
    final upgraded = withKildeEvidence([
      ...base,
      for (final id in legacyEvidenceIds) legacy(id),
    ]);
    expect(upgraded!.where((q) => legacyEvidenceIds.contains(q.id)), isEmpty);
    expect(upgraded.where((q) => q.id == 'evidencias'), hasLength(1));
  });

  test('no se repite si ya lo tiene ni toca otros formularios', () {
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

  test('los archivos de las preguntas antiguas pasan al espacio libre', () {
    expect(
      mergedEvidenceUrls({
        'fotos_punto_captacion': ['a.jpg', 'b.jpg'],
        'documentos': 'c.pdf',
        'evidencias': ['b.jpg', 'd.png'],
      }),
      ['b.jpg', 'd.png', 'a.jpg', 'c.pdf'],
    );
  });
}
