import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:nereus_app/features/crm/domain/report.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

const _navy = PdfColor.fromInt(0xFF193665);
const _blue = PdfColor.fromInt(0xFF2D5FAE);
const _lime = PdfColor.fromInt(0xFFD6DB12);
const _line = PdfColor.fromInt(0xFFE1E6EE);
const _zebra = PdfColor.fromInt(0xFFF4F6F8);
const _muted = PdfColor.fromInt(0xFF5D6672);

// A4 horizontal con márgenes de 28: 786 pt de ancho útil.
const _margin = 28.0;
const _contentWidth = 842 - _margin * 2;
const _gap = 16.0;
const _halfWidth = (_contentWidth - _gap) / 2;

/// Escribe el informe como PDF horizontal con la identidad Ikolu 3:
/// banda de marca, recuadros de cifras, tablas pequeñas en dos columnas y el
/// detalle ancho en página aparte. Usa Inter incluida en la app para las
/// tildes y la ñ.
Future<Uint8List> reportToPdf(Report report) async {
  final font = pw.Font.ttf(await rootBundle.load('assets/fonts/Inter.ttf'));
  final mark = pw.MemoryImage(
    (await rootBundle.load('assets/images/ikolu3-mark.png')).buffer
        .asUint8List(),
  );
  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: font, bold: font),
    title: report.title,
    author: 'IKOLU3',
  );

  final kpiSheets = [
    for (final s in report.sheets)
      if (s.kpis) s,
  ];
  // La evolución semanal (la más alta) va al final para no dejar huecos.
  final compact = [
    for (final s in report.sheets)
      if (!s.kpis && !_isWide(s) && s.name != 'Semanal') s,
    for (final s in report.sheets)
      if (!s.kpis && !_isWide(s) && s.name == 'Semanal') s,
  ];
  final wide = [
    for (final s in report.sheets)
      if (_isWide(s)) s,
  ];

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.fromLTRB(_margin, _margin, _margin, 34),
      header: (context) => context.pageNumber == 1
          ? pw.SizedBox()
          : pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 10),
              child: pw.Row(
                children: [
                  pw.Image(mark, width: 14, height: 14),
                  pw.SizedBox(width: 6),
                  pw.Text(
                    report.title,
                    style: const pw.TextStyle(fontSize: 9, color: _muted),
                  ),
                ],
              ),
            ),
      footer: (context) => pw.Column(
        children: [
          pw.Divider(color: _line, thickness: 0.5, height: 8),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'IKOLU3 · ${report.title}',
                style: const pw.TextStyle(fontSize: 8, color: _muted),
              ),
              pw.Text(
                'Página ${context.pageNumber} de ${context.pagesCount}',
                style: const pw.TextStyle(fontSize: 8, color: _muted),
              ),
            ],
          ),
        ],
      ),
      build: (context) => [
        _brandBand(report, mark),
        pw.SizedBox(height: 18),
        for (final sheet in kpiSheets) _kpis(sheet),
        // Pares de tablas pequeñas: cada fila es un hijo propio para que la
        // página pueda cortar entre filas sin partir una tabla.
        for (var i = 0; i < compact.length; i += 2) ...[
          pw.SizedBox(height: 14),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _section(compact[i], _halfWidth),
              pw.SizedBox(width: _gap),
              if (i + 1 < compact.length)
                _section(compact[i + 1], _halfWidth)
              else
                pw.SizedBox(width: _halfWidth),
            ],
          ),
        ],
        for (var i = 0; i < wide.length; i++) ...[
          // El detalle ancho empieza en página propia, salvo que no haya nada
          // antes: así no queda una primera página con solo el encabezado.
          if (kpiSheets.isNotEmpty || compact.isNotEmpty || i > 0) pw.NewPage(),
          ..._sectionParts(wide[i], _contentWidth),
        ],
      ],
    ),
  );
  return doc.save();
}

/// Tablas anchas o largas van a ancho completo; las demás, en dos columnas.
bool _isWide(ReportSheet s) => s.headers.length > 4 || s.rows.length > 14;

pw.Widget _brandBand(Report report, pw.ImageProvider mark) {
  return pw.Column(
    children: [
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: const pw.BoxDecoration(
          color: _navy,
          borderRadius: pw.BorderRadius.only(
            topLeft: pw.Radius.circular(8),
            topRight: pw.Radius.circular(8),
          ),
        ),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Image(mark, width: 34, height: 34),
            pw.SizedBox(width: 12),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'IKOLU3',
                  style: const pw.TextStyle(
                    fontSize: 11,
                    color: PdfColors.white,
                    letterSpacing: 3,
                  ),
                ),
                pw.Text(
                  'Smart Hydro',
                  style: const pw.TextStyle(
                    fontSize: 8,
                    color: PdfColor.fromInt(0xFFC7D8F3),
                  ),
                ),
              ],
            ),
            pw.Spacer(),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  report.title,
                  style: const pw.TextStyle(
                    fontSize: 18,
                    color: PdfColors.white,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  report.subtitle,
                  style: const pw.TextStyle(
                    fontSize: 9,
                    color: PdfColor.fromInt(0xFFC7D8F3),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      // Filo de acento lima bajo la banda.
      pw.Container(height: 3, color: _lime),
    ],
  );
}

/// Cifras clave en recuadros iguales. Hasta [_kpiPerRow] por fila: más de eso
/// no caben sin partir los números, así que siguen en otra fila.
const _kpiPerRow = 5;

pw.Widget _kpis(ReportSheet sheet) {
  final rows = <pw.Widget>[];
  for (var start = 0; start < sheet.rows.length; start += _kpiPerRow) {
    final chunk = sheet.rows.skip(start).take(_kpiPerRow).toList();
    rows.add(
      pw.Padding(
        padding: pw.EdgeInsets.only(top: start == 0 ? 0 : 10),
        child: pw.Row(
          children: [
            for (var i = 0; i < _kpiPerRow; i++) ...[
              if (i > 0) pw.SizedBox(width: 10),
              pw.Expanded(
                child: i < chunk.length ? _kpiTile(chunk[i]) : pw.SizedBox(),
              ),
            ],
          ],
        ),
      ),
    );
  }
  return pw.Column(children: rows);
}

pw.Widget _kpiTile(List<Object> row) {
  final label = '${row[0]}'.replaceAll(RegExp(r' \((%|CLP)\)'), '');
  return pw.Container(
    height: 58,
    decoration: const pw.BoxDecoration(
      color: _zebra,
      border: pw.Border(left: pw.BorderSide(color: _blue, width: 3)),
    ),
    padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      mainAxisAlignment: pw.MainAxisAlignment.center,
      children: [
        pw.FittedBox(
          fit: pw.BoxFit.scaleDown,
          alignment: pw.Alignment.centerLeft,
          child: pw.Text(
            _kpiValue(row),
            style: const pw.TextStyle(fontSize: 22, color: _navy),
          ),
        ),
        pw.SizedBox(height: 3),
        pw.Text(label, style: const pw.TextStyle(fontSize: 9, color: _muted)),
      ],
    ),
  );
}

/// Miles con punto, como se lee en Chile: 12500000 → 12.500.000.
String _grouped(int n) {
  final digits = n.abs().toString();
  final out = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write('.');
    out.write(digits[i]);
  }
  return out.toString();
}

/// Cifra del recuadro: miles con punto, `$` si la etiqueta es en pesos y `%`
/// si es porcentaje.
String _kpiValue(List<Object> row) {
  final v = row[1];
  if (v is String && v.isEmpty) return '—';
  final label = '${row[0]}';
  final text = switch (v) {
    int() => _grouped(v),
    double() when v == v.roundToDouble() => _grouped(v.toInt()),
    _ => '$v',
  };
  if (label.contains('(%)')) return '$text %';
  if (label.contains('(CLP)')) return '\$ $text';
  return text;
}

/// Celda de tabla: los enteros con miles.
String _cell(Object v) => v is int ? _grouped(v) : '$v';

/// Tabla pequeña en un bloque de ancho fijo (para ir en pares).
pw.Widget _section(ReportSheet sheet, double width) => pw.SizedBox(
  width: width,
  child: pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: _sectionParts(sheet, width),
  ),
);

/// Título y tabla de una hoja. Las anchas se entregan como hijos sueltos de la
/// página para que la tabla pueda continuar en la página siguiente.
List<pw.Widget> _sectionParts(ReportSheet sheet, double width) {
  final numeric = [
    for (var c = 0; c < sheet.headers.length; c++)
      c > 0 &&
          sheet.rows.isNotEmpty &&
          sheet.rows.every((r) => r[c] is num || '${r[c]}'.isEmpty),
  ];
  final widths =
      sheet.widths ??
      [
        for (var c = 0; c < sheet.headers.length; c++)
          if (c == 0) 2.4 else 1.0,
      ];
  final size = width == _contentWidth ? 7.0 : 8.5;
  final alignments = {
    for (var c = 0; c < numeric.length; c++)
      c: numeric[c] ? pw.Alignment.centerRight : pw.Alignment.centerLeft,
  };
  return [
    pw.Row(
      children: [
        pw.Container(width: 3, height: 12, color: _blue),
        pw.SizedBox(width: 6),
        pw.Text(
          sheet.title,
          style: const pw.TextStyle(fontSize: 12, color: _navy),
        ),
      ],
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
          for (final row in sheet.rows) [for (final v in row) _cell(v)],
        ],
        columnWidths: {
          for (var c = 0; c < widths.length; c++)
            c: pw.FlexColumnWidth(widths[c]),
        },
        headerStyle: pw.TextStyle(fontSize: size, color: PdfColors.white),
        headerDecoration: const pw.BoxDecoration(color: _navy),
        cellStyle: pw.TextStyle(fontSize: size),
        cellPadding: pw.EdgeInsets.symmetric(
          horizontal: width == _contentWidth ? 4.0 : 6.0,
          vertical: 3.5,
        ),
        oddRowDecoration: const pw.BoxDecoration(color: _zebra),
        border: const pw.TableBorder(
          bottom: pw.BorderSide(color: _line, width: 0.5),
        ),
        cellAlignments: alignments,
        headerAlignments: alignments,
      ),
  ];
}
