import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_csv.dart';
import 'package:nereus_app/features/crm/domain/lead_date_range.dart';

void main() {
  final today = DateTime(2026, 12, 15);

  group('LeadDateRange', () {
    test('presets cuentan desde hoy, con ambos extremos inclusivos', () {
      final week = LeadDateRange.preset(LeadDatePreset.last7, today);
      expect(week.createdFromParam, '2026-12-09');
      expect(week.createdToParam, '2026-12-15');

      final today0 = LeadDateRange.preset(LeadDatePreset.today, today);
      expect(today0.createdFromParam, '2026-12-15');
      expect(today0.createdToParam, '2026-12-15');

      final month = LeadDateRange.preset(LeadDatePreset.last30, today);
      expect(month.createdFromParam, '2026-11-16');
    });

    test('Todo no envía parámetros', () {
      final all = LeadDateRange.preset(LeadDatePreset.all, today);
      expect(all.isAll, isTrue);
      expect(all.createdFromParam, isNull);
      expect(all.createdToParam, isNull);
    });

    test('contains respeta el día de calendario y mantiene lo sin fecha', () {
      final range = LeadDateRange.preset(LeadDatePreset.last7, today);
      expect(range.contains(DateTime(2026, 12, 9, 12)), isTrue);
      expect(range.contains(DateTime(2026, 12, 15, 12)), isTrue);
      expect(range.contains(DateTime(2026, 12, 8, 12)), isFalse);
      expect(range.contains(DateTime(2026, 12, 16, 12)), isFalse);
      expect(range.contains(null), isTrue);
    });

    test('matchingPreset reconoce presets y marca rangos personalizados', () {
      expect(
        LeadDateRange.preset(
          LeadDatePreset.last30,
          today,
        ).matchingPreset(today),
        LeadDatePreset.last30,
      );
      expect(LeadDateRange.all.matchingPreset(today), LeadDatePreset.all);
      final custom = LeadDateRange(
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 3),
      );
      expect(custom.matchingPreset(today), isNull);
    });
  });

  group('leadsToCsv', () {
    test('escribe encabezados con BOM y escapa separadores y comillas', () {
      final csv = leadsToCsv([
        LeadItem(
          id: '1',
          firstName: 'Ana',
          lastName: 'Pérez',
          company: 'Agrícola "Los; Aromos"',
          status: 'CONTACTED',
          requirementOutcome: 'with_requirement',
          requirementDueDate: DateTime(2026, 12, 20, 12),
          requirementAssignedToName: 'Martín Soto',
          createdAt: DateTime(2026, 11, 2, 12),
        ),
        const LeadItem(id: '2', firstName: 'Carlos'),
      ]);

      final lines = csv.substring(1).split('\n');
      expect(csv.startsWith('﻿'), isTrue);
      expect(
        lines[0],
        'Nombre;Empresa;Estado;Requerimiento;Fecha del requerimiento;'
        'Responsable;Último requerimiento;Fecha de creación',
      );
      expect(
        lines[1],
        'Ana Pérez;"Agrícola ""Los; Aromos""";Contactado;Con requerimiento;'
        '20-12-2026;Martín Soto;;02-11-2026',
      );
      expect(lines[2], 'Carlos;;Nuevo;No contactado;;;;');
    });
  });
}
