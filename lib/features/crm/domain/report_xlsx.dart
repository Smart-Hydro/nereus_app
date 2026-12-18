import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:nereus_app/features/crm/domain/report.dart';

/// Escribe el informe como libro XLSX: una hoja por tabla, con título,
/// encabezados en negrita y los números como números.
Uint8List reportToXlsx(Report report) {
  final book = Excel.createExcel();
  final defaultSheet = book.getDefaultSheet();
  final used = <String>{};
  for (final sheet in report.sheets) {
    var name = sheet.name.length > 31
        ? sheet.name.substring(0, 31)
        : sheet.name;
    while (!used.add(name)) {
      name = '${name.substring(0, name.length > 28 ? 28 : name.length)}_';
    }
    final out = book[name];
    out.appendRow([TextCellValue(report.title)]);
    out.appendRow([TextCellValue(report.subtitle)]);
    out.appendRow([TextCellValue('')]);
    out.appendRow([for (final h in sheet.headers) TextCellValue(h)]);
    final headerRow = 3;
    for (var c = 0; c < sheet.headers.length; c++) {
      out
          .cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: headerRow))
          .cellStyle = CellStyle(
        bold: true,
        backgroundColorHex: ExcelColor.fromHexString('#193665'),
        fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
      );
      out.setColumnWidth(c, c == 0 ? 28 : 18);
    }
    out
        .cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0))
        .cellStyle = CellStyle(
      bold: true,
      fontSize: 14,
    );
    for (final row in sheet.rows) {
      out.appendRow([
        for (final v in row)
          switch (v) {
            int() => IntCellValue(v),
            double() => DoubleCellValue(v),
            _ => TextCellValue('$v'),
          },
      ]);
      // Miles con separador para que las cifras grandes se lean.
      final r = out.maxRows - 1;
      for (var c = 0; c < row.length; c++) {
        if (row[c] is int) {
          out
              .cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r))
              .cellStyle = CellStyle(
            numberFormat: NumFormat.standard_3,
          );
        }
      }
    }
  }
  if (defaultSheet != null && !used.contains(defaultSheet)) {
    book.delete(defaultSheet);
  }
  final bytes = book.encode();
  if (bytes == null) throw StateError('No se pudo generar el archivo Excel.');
  return Uint8List.fromList(bytes);
}
