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

  pw.Widget meta(String label, String value, {int flex = 1}) => pw.Expanded(
    flex: flex,
    child: pw.Padding(
      padding: const pw.EdgeInsets.only(right: 12),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            label.toUpperCase(),
            style: const pw.TextStyle(
              fontSize: 7,
              color: _muted,
              letterSpacing: 0.6,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(value, style: const pw.TextStyle(fontSize: 10)),
        ],
      ),
    ),
  );

  /// Campo en dos líneas: etiqueta pequeña arriba y respuesta debajo.
  pw.Widget field(LevantamientoQuestion q, Object? value) => pw.Padding(
    padding: const pw.EdgeInsets.only(right: 14, bottom: 9),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          q.label,
          style: const pw.TextStyle(fontSize: 8, color: _muted),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          levantamientoAnswerText(q, value),
          style: const pw.TextStyle(fontSize: 10.5),
        ),
      ],
    ),
  );

  pw.Widget sectionBar(String title) => pw.Container(
    width: double.infinity,
    margin: const pw.EdgeInsets.only(bottom: 10),
    padding: const pw.EdgeInsets.fromLTRB(0, 0, 0, 5),
    decoration: const pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: _navy, width: 1.4)),
    ),
    child: pw.Text(
      title,
      style: const pw.TextStyle(fontSize: 11.5, color: _navy),
    ),
  );

  final client = (survey.clientName ?? '').isEmpty ? '—' : survey.clientName!;
  final deal = (opportunityTitle ?? '').isEmpty ? '—' : opportunityTitle!;
  final saved = savedAt ?? survey.completedAt ?? survey.createdAt;
  final total = survey.questions.length;
  final filled = survey.questions.where((q) => !isBlank(answers[q.id])).length;

  final blocks = <pw.Widget>[
    pw.Container(
      padding: const pw.EdgeInsets.fromLTRB(16, 14, 4, 6),
      decoration: pw.BoxDecoration(
        color: _zebra,
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              meta('Cliente', client, flex: 3),
              meta('Oportunidad', deal, flex: 3),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              meta(
                'Levantado por',
                (contact ?? '').isEmpty ? '—' : contact!,
                flex: 3,
              ),
              meta('Fecha', saved == null ? '—' : NereusFormat.date(saved)),
              meta('Avance', '$filled de $total'),
            ],
          ),
          pw.SizedBox(height: 6),
        ],
      ),
    ),
    pw.SizedBox(height: 22),
  ];

  for (final (title, questions) in levantamientoGroups(survey.questions)) {
    final cells = <(LevantamientoQuestion, Object?)>[];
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
              pw.Text(
                q.label,
                style: const pw.TextStyle(fontSize: 9, color: _muted),
              ),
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
      cells.add((q, value));
    }
    final rows = <pw.Widget>[];
    var i = 0;
    while (i < cells.length) {
      final (q, v) = cells[i];
      final long =
          levantamientoAnswerText(q, v).length > 48 || q.label.length > 46;
      final next = i + 1 < cells.length ? cells[i + 1] : null;
      final nextLong =
          next != null &&
          (levantamientoAnswerText(next.$1, next.$2).length > 48 ||
              next.$1.label.length > 46);
      if (long || next == null || nextLong) {
        rows.add(field(q, v));
        i += 1;
      } else {
        rows.add(
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(child: field(q, v)),
              pw.Expanded(child: field(next.$1, next.$2)),
            ],
          ),
        );
        i += 2;
      }
    }
    blocks.addAll([
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [sectionBar(title), if (rows.isNotEmpty) rows.first],
      ),
      ...rows.skip(1),
      if (evidence.isNotEmpty) pw.SizedBox(height: 8),
      ...evidence,
      pw.SizedBox(height: 16),
    ]);
  }

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(44, 40, 44, 44),
      header: (context) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 18),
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
                    style: const pw.TextStyle(fontSize: 14, color: _navy),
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
