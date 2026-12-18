import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/features/fichas/domain/ficha_mapping.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/domain/levantamiento_pdf.dart';

/// El levantamiento como libro XLSX: una hoja con sección, pregunta y
/// respuesta (los números como números) y otra con las evidencias.
Uint8List levantamientoToXlsx({
  required Levantamiento survey,
  required Map<String, Object?> answers,
  String? contact,
  String? opportunityTitle,
  DateTime? savedAt,
}) {
  final book = Excel.createExcel();
  final first = book.getDefaultSheet();
  final out = book['Levantamiento'];
  final saved = savedAt ?? survey.completedAt ?? survey.createdAt;
  CellStyle head() => CellStyle(
    bold: true,
    backgroundColorHex: ExcelColor.fromHexString('#193665'),
    fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
  );

  out.appendRow([TextCellValue(survey.title)]);
  out
      .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0))
      .cellStyle = CellStyle(
    bold: true,
    fontSize: 14,
  );
  for (final (label, value) in [
    ('Cliente', survey.clientName ?? '—'),
    ('Oportunidad', opportunityTitle ?? '—'),
    ('Levantado por', (contact ?? '').isEmpty ? '—' : contact!),
    ('Fecha', saved == null ? '—' : NereusFormat.date(saved)),
  ]) {
    out.appendRow([TextCellValue(label), TextCellValue(value)]);
  }
  out.appendRow([TextCellValue('')]);
  final headerRow = out.maxRows;
  out.appendRow([
    TextCellValue('Sección'),
    TextCellValue('Pregunta'),
    TextCellValue('Respuesta'),
  ]);
  for (var c = 0; c < 3; c++) {
    out
            .cell(
              CellIndex.indexByColumnRow(columnIndex: c, rowIndex: headerRow),
            )
            .cellStyle =
        head();
  }
  out
    ..setColumnWidth(0, 30)
    ..setColumnWidth(1, 52)
    ..setColumnWidth(2, 60);

  final evidence = <(String, String, String)>[];
  for (final (group, questions) in levantamientoGroups(survey.questions)) {
    for (final q in questions) {
      final value = answers[q.id];
      final isFile =
          q.type == LevantamientoQuestionType.image ||
          q.type == LevantamientoQuestionType.file;
      if (isFile) {
        final urls = fileAnswerUrls(value);
        for (final url in urls) {
          evidence.add((q.label, fileNameOfUrl(url), url));
        }
        out.appendRow([
          TextCellValue(group),
          TextCellValue(q.label),
          TextCellValue(
            urls.isEmpty
                ? '—'
                : '${urls.length} archivo${urls.length == 1 ? '' : 's'} '
                      '(ver hoja Evidencias)',
          ),
        ]);
        continue;
      }
      final isNumber =
          q.type == LevantamientoQuestionType.number ||
          q.type == LevantamientoQuestionType.decimal ||
          q.type == LevantamientoQuestionType.integer;
      final number = isBlank(value) || !isNumber
          ? null
          : num.tryParse('$value');
      out.appendRow([
        TextCellValue(group),
        TextCellValue(q.label),
        switch (number) {
          int() => IntCellValue(number),
          double() => DoubleCellValue(number),
          _ => TextCellValue(levantamientoAnswerText(q, value)),
        },
      ]);
    }
  }

  final files = book['Evidencias'];
  files.appendRow([
    TextCellValue('Pregunta'),
    TextCellValue('Archivo'),
    TextCellValue('Enlace'),
  ]);
  for (var c = 0; c < 3; c++) {
    files
            .cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0))
            .cellStyle =
        head();
  }
  files
    ..setColumnWidth(0, 44)
    ..setColumnWidth(1, 40)
    ..setColumnWidth(2, 70);
  for (final (question, name, url) in evidence) {
    files.appendRow([
      TextCellValue(question),
      TextCellValue(name),
      TextCellValue(url),
    ]);
  }
  if (evidence.isEmpty) {
    files.appendRow([TextCellValue('Sin evidencias adjuntas.')]);
  }

  if (first != null && first != 'Levantamiento') book.delete(first);
  return Uint8List.fromList(book.encode() ?? const []);
}
