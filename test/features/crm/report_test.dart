import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_indicators.dart';
import 'package:nereus_app/features/crm/domain/report.dart';
import 'package:nereus_app/features/crm/domain/report_pdf.dart';
import 'package:nereus_app/features/crm/domain/report_xlsx.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2026, 12, 17);
  final leads = [
    LeadItem(
      id: '1',
      firstName: 'Ana',
      lastName: 'Muñoz',
      company: 'Aguas Ñuble',
      createdAt: DateTime(2026, 12, 1),
    ),
    const LeadItem(
      id: '2',
      firstName: 'Beto',
      status: 'CONVERTED',
      priority: 'HIGH',
    ),
  ];

  test('informe de prospectos: encabezados y filas', () {
    final r = leadsReport(leads, rangeLabel: 'Todas las fechas', now: now);
    expect(r.filename, 'prospectos-2026-12-17');
    final sheet = r.sheets.single;
    expect(sheet.rows, hasLength(2));
    expect(sheet.rows.first.length, sheet.headers.length);
    expect(sheet.rows.first.first, 'Ana Muñoz');
  });

  test('informe de indicadores trae un bloque por gráfico y el detalle', () {
    final r = indicatorsReport(
      LeadIndicators(leads, now: now),
      rangeLabel: 'Todas las fechas',
      now: now,
    );
    expect(r.sheets.map((s) => s.name), [
      'Resumen',
      'Embudo',
      'Semanal',
      'Por origen',
      'Por responsable',
      'Por urgencia',
      'Por estado',
      'Antigüedad',
      'Prospectos',
    ]);
    for (final s in r.sheets) {
      for (final row in s.rows) {
        expect(row.length, s.headers.length, reason: s.name);
      }
    }
  });

  test('xlsx se abre de nuevo con sus hojas, tildes y números', () {
    final r = indicatorsReport(
      LeadIndicators(leads, now: now),
      rangeLabel: 'Todas las fechas',
      now: now,
    );
    final book = Excel.decodeBytes(reportToXlsx(r));
    expect(book.tables.keys, containsAll(['Resumen', 'Prospectos']));
    expect(book.tables.keys, isNot(contains('Sheet1')));
    final resumen = book.tables['Resumen']!;
    // Fila 5 (índice 4): "Prospectos" = 2, guardado como número.
    expect(resumen.rows[4][0]!.value.toString(), 'Prospectos');
    expect(resumen.rows[4][1]!.value, isA<IntCellValue>());
    final detalle = book.tables['Prospectos']!;
    expect(detalle.rows[4][0]!.value.toString(), 'Ana Muñoz');
  });

  test('pdf se genera con tildes y empieza con la firma %PDF', () async {
    final r = leadsReport(leads, rangeLabel: 'Todas las fechas', now: now);
    final bytes = await reportToPdf(r);
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    expect(bytes.length, greaterThan(1000));
  });

  test(
    'un informe de una sola tabla ancha no deja la primera página vacía',
    () async {
      final report = Report(
        title: 'Agenda de contactos',
        subtitle: 'Todas las fechas',
        filename: 'agenda',
        sheets: [
          ReportSheet(
            name: 'Contactos',
            title: 'Contactos (17)',
            headers: const ['Empresa', 'Nombre', 'Cargo', 'Correo', 'Teléfono'],
            rows: [
              for (var i = 0; i < 17; i++)
                ['Empresa $i', 'Persona $i', '', 'p$i@ejemplo.cl', '98000$i'],
            ],
          ),
        ],
      );
      final bytes = await reportToPdf(report);
      final pages = RegExp(
        r'/Type\s*/Page(?!s)',
      ).allMatches(String.fromCharCodes(bytes)).length;
      expect(pages, 1);
    },
  );
}
