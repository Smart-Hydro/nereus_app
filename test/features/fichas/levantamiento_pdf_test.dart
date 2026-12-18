import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:excel/excel.dart';
import 'package:nereus_app/features/fichas/domain/levantamiento_pdf.dart';
import 'package:nereus_app/features/fichas/domain/levantamiento_xlsx.dart';

// PNG de 1x1 píxel.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('las respuestas de archivo aceptan una URL o una lista', () {
    expect(fileAnswerUrls(null), isEmpty);
    expect(fileAnswerUrls('/media/a.jpg'), ['/media/a.jpg']);
    expect(fileAnswerUrls(['/media/a.jpg', '/media/b.pdf']), hasLength(2));
    expect(isImageName('/media/foto%201.JPG?x=1'), isTrue);
    expect(isImageName('plano.pdf'), isFalse);
    expect(fileNameOfUrl('/media/foto%201.jpg'), 'foto 1.jpg');
  });

  test('el archivo se sube con el nombre que se le puso', () {
    expect(
      evidenceUploadName('Bomba del pozo 1', 'IMG_2031.JPG'),
      'Bomba del pozo 1.jpg',
    );
    expect(evidenceUploadName('plano.pdf', 'x.pdf'), 'plano.pdf');
    expect(evidenceUploadName('  ', 'IMG_2031.jpg'), 'IMG_2031.jpg');
    expect(evidenceUploadName('a/b:c', 'f.png'), 'a b c.png');
    expect(evidenceSuggestedName('IMG_2031.jpg'), 'IMG_2031');
    expect(
      fileNameOfUrl('/media/Bomba_del_pozo_1.jpg'),
      'Bomba del pozo 1.jpg',
    );
  });

  test('el PDF del levantamiento se arma con respuestas e imágenes', () async {
    final survey = Levantamiento(
      id: 's1',
      title: 'Levantamiento Pozo Norte',
      clientName: 'Agrícola Valle del Itata SpA',
      questions: const [
        LevantamientoQuestion(
          id: 'pozo',
          label: 'Nombre del punto de captación',
          group: '4. Punto de captación',
        ),
        LevantamientoQuestion(
          id: 'daa',
          label: '¿Cuenta con DAA?',
          type: LevantamientoQuestionType.boolean,
          group: '4. Punto de captación',
        ),
        LevantamientoQuestion(
          id: 'fotos',
          label: 'Fotos del punto de captación',
          type: LevantamientoQuestionType.image,
          group: '6. Evidencias',
        ),
      ],
    );
    final bytes = await levantamientoToPdf(
      survey: survey,
      answers: {
        'pozo': 'Pozo 3',
        'daa': true,
        'fotos': ['/media/pozo.png'],
      },
      images: {'/media/pozo.png': Uint8List.fromList(_png)},
      contact: 'Camila Rojas',
      opportunityTitle: 'Telemetría pozo 3',
    );
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    expect(
      levantamientoAnswerText(survey.questions[1], true),
      'Sí',
    );
    expect(levantamientoGroups(survey.questions), hasLength(2));
  });

  test('el Excel del levantamiento trae respuestas y evidencias', () {
    const survey = Levantamiento(
      id: 's1',
      title: 'Levantamiento Pozo Norte',
      questions: [
        LevantamientoQuestion(
          id: 'caudal',
          label: 'Caudal (L/s)',
          type: LevantamientoQuestionType.decimal,
          group: '4. Punto de captación',
        ),
        LevantamientoQuestion(
          id: 'fotos',
          label: 'Fotos',
          type: LevantamientoQuestionType.image,
          group: '6. Evidencias',
        ),
      ],
    );
    final bytes = levantamientoToXlsx(
      survey: survey,
      answers: {
        'caudal': '12.5',
        'fotos': ['/media/pozo.png'],
      },
    );
    final book = Excel.decodeBytes(bytes);
    expect(book.tables.keys, containsAll(['Levantamiento', 'Evidencias']));
    final rows = book['Levantamiento'].rows;
    expect(
      rows.any((r) => r.any((c) => c?.value is DoubleCellValue)),
      isTrue,
    );
    expect(
      book['Evidencias'].rows.last.map((c) => c?.value.toString()),
      contains('pozo.png'),
    );
  });
}
