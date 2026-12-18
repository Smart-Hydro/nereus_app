import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/features/fichas/domain/ficha_mapping.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

const _navy = PdfColor.fromInt(0xFF193665);
const _blue = PdfColor.fromInt(0xFF2D5FAE);
const _line = PdfColor.fromInt(0xFFE1E6EE);
const _zebra = PdfColor.fromInt(0xFFF4F6F8);
const _muted = PdfColor.fromInt(0xFF5D6672);

/// Respuesta en texto para el PDF: Sí/No, listas y fechas legibles.
String levantamientoAnswerText(LevantamientoQuestion q, Object? value) {
  if (isBlank(value)) return '—';
  if (value is bool) return value ? 'Sí' : 'No';
  if (value is List) return value.map((e) => '$e').join(', ');
  return '$value';
}

/// Las preguntas agrupadas por sección, en el orden del formulario.
List<(String, List<LevantamientoQuestion>)> levantamientoGroups(
  List<LevantamientoQuestion> questions,
) {
  final groups = <String, List<LevantamientoQuestion>>{};
  for (final q in questions) {
    groups.putIfAbsent(q.group ?? 'Preguntas', () => []).add(q);
  }
  return [for (final e in groups.entries) (e.key, e.value)];
}

/// El levantamiento tal como quedó: datos del cliente y la oportunidad, cada
/// sección con sus respuestas y las imágenes de evidencia con su nombre.
/// [images] trae los bytes de cada URL de imagen ya descargada.
Future<Uint8List> levantamientoToPdf({
  required Levantamiento survey,
  required Map<String, Object?> answers,
  required Map<String, Uint8List> images,
  String? contact,
  String? opportunityTitle,
  DateTime? savedAt,
}) async {
  final font = pw.Font.ttf(await rootBundle.load('assets/fonts/Inter.ttf'));
  final mark = pw.MemoryImage(
    (await rootBundle.load('assets/images/ikolu3-mark.png')).buffer
        .asUint8List(),
  );
  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: font, bold: font),
    title: survey.title,
    author: 'IKOLU3',
  );

  pw.Widget meta(String label, String value) => pw.Expanded(
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label.toUpperCase(),
          style: const pw.TextStyle(fontSize: 7.5, color: _muted),
        ),
        pw.SizedBox(height: 2),
        pw.Text(value, style: const pw.TextStyle(fontSize: 10)),
      ],
    ),
  );

  final client = (survey.clientName ?? '').isEmpty ? '—' : survey.clientName!;
  final deal = (opportunityTitle ?? '').isEmpty ? '—' : opportunityTitle!;
  final saved = savedAt ?? survey.completedAt ?? survey.createdAt;
  final total = survey.questions.length;
  final filled = survey.questions.where((q) => !isBlank(answers[q.id])).length;

  final blocks = <pw.Widget>[
    pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: _zebra,
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Row(
        children: [
          meta('Cliente', client),
          meta('Oportunidad', deal),
          meta('Levantado por', (contact ?? '').isEmpty ? '—' : contact!),
          meta('Fecha', saved == null ? '—' : NereusFormat.date(saved)),
          meta('Avance', '$filled de $total'),
        ],
      ),
    ),
    pw.SizedBox(height: 14),
  ];

  for (final (title, questions) in levantamientoGroups(survey.questions)) {
    final rows = <pw.Widget>[];
    final evidence = <pw.Widget>[];
    for (final q in questions) {
      final value = answers[q.id];
      final isFile =
          q.type == LevantamientoQuestionType.image ||
          q.type == LevantamientoQuestionType.file;
      if (isFile) {
        final urls = fileAnswerUrls(value);
        final shots = <pw.Widget>[];
        final names = <String>[];
        for (final url in urls) {
          final name = fileNameOfUrl(url);
          final bytes = images[url];
          if (bytes != null && isImageName(name)) {
            shots.add(
              pw.Container(
                width: 160,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      height: 110,
                      width: 160,
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: _line),
                      ),
                      child: pw.Image(
                        pw.MemoryImage(bytes),
                        fit: pw.BoxFit.cover,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      name,
                      maxLines: 1,
                      style: const pw.TextStyle(fontSize: 7.5, color: _muted),
                    ),
                  ],
                ),
              ),
            );
          } else {
            names.add(name);
          }
        }
        evidence.add(
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(q.label, style: pw.TextStyle(fontSize: 9, color: _muted)),
              pw.SizedBox(height: 4),
              if (urls.isEmpty)
                pw.Text('Sin archivos', style: const pw.TextStyle(fontSize: 10))
              else ...[
                if (shots.isNotEmpty)
                  pw.Wrap(spacing: 10, runSpacing: 10, children: shots),
                for (final n in names)
                  pw.Text(
                    'Archivo: $n',
                    style: const pw.TextStyle(fontSize: 10),
                  ),
              ],
              pw.SizedBox(height: 8),
            ],
          ),
        );
        continue;
      }
      rows.add(
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 6),
          decoration: pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: _line)),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                flex: 4,
                child: pw.Text(
                  q.label,
                  style: const pw.TextStyle(fontSize: 9, color: _muted),
                ),
              ),
              pw.Expanded(
                flex: 5,
                child: pw.Text(
                  levantamientoAnswerText(q, value),
                  style: const pw.TextStyle(fontSize: 10),
                ),
              ),
            ],
          ),
        ),
      );
    }
    blocks.addAll([
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 6),
        color: _navy,
        child: pw.Text(
          title,
          style: pw.TextStyle(color: PdfColors.white, fontSize: 10.5),
        ),
      ),
      ...rows,
      if (evidence.isNotEmpty) pw.SizedBox(height: 8),
      ...evidence,
      pw.SizedBox(height: 12),
    ]);
  }

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(32, 32, 32, 36),
      header: (context) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 12),
        child: pw.Row(
          children: [
            pw.Image(mark, height: 24),
            pw.SizedBox(width: 8),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'LEVANTAMIENTO',
                    style: const pw.TextStyle(fontSize: 8, color: _blue),
                  ),
                  pw.Text(
                    survey.title,
                    style: pw.TextStyle(fontSize: 14, color: _navy),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Smart Hydro · Página ${context.pageNumber} de ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: _muted),
        ),
      ),
      build: (context) => blocks,
    ),
  );
  return doc.save();
}
