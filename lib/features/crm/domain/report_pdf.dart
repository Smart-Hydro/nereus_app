import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:nereus_app/features/crm/domain/report.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

const _navy = PdfColor.fromInt(0xFF193665);
const _line = PdfColor.fromInt(0xFFE1E6EE);
const _muted = PdfColor.fromInt(0xFF5D6672);

/// Escribe el informe como PDF horizontal: título, rango y una tabla por hoja.
/// Usa Inter incluida en la app para que las tildes y la ñ salgan bien.
Future<Uint8List> reportToPdf(Report report) async {
  final font = pw.Font.ttf(await rootBundle.load('assets/fonts/Inter.ttf'));
  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: font, bold: font),
    title: report.title,
    author: 'IKOLU3',
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(28),
      header: (context) => context.pageNumber == 1
          ? pw.SizedBox()
          : pw.Text(
              report.title,
              style: const pw.TextStyle(fontSize: 9, color: _muted),
            ),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'IKOLU3 · ${context.pageNumber}/${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: _muted),
        ),
      ),
      build: (context) => [
        pw.Text(
          report.title,
          style: const pw.TextStyle(fontSize: 20, color: _navy),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          report.subtitle,
          style: const pw.TextStyle(fontSize: 10, color: _muted),
        ),
        for (final sheet in report.sheets) ...[
          pw.SizedBox(height: 18),
          pw.Text(
            sheet.title,
            style: const pw.TextStyle(fontSize: 13, color: _navy),
          ),
          pw.SizedBox(height: 6),
          if (sheet.rows.isEmpty)
            pw.Text(
              'Sin datos en el rango.',
              style: const pw.TextStyle(fontSize: 9, color: _muted),
            )
          else
            pw.TableHelper.fromTextArray(
              headers: sheet.headers,
              data: [
                for (final row in sheet.rows) [for (final v in row) '$v'],
              ],
              headerStyle: const pw.TextStyle(
                fontSize: 8,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(color: _navy),
              cellStyle: const pw.TextStyle(fontSize: 8),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 3,
              ),
              border: const pw.TableBorder(
                horizontalInside: pw.BorderSide(color: _line, width: 0.5),
                bottom: pw.BorderSide(color: _line, width: 0.5),
              ),
              cellAlignment: pw.Alignment.centerLeft,
            ),
        ],
      ],
    ),
  );
  return doc.save();
}
