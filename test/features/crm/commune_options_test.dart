import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/domain/commune_options.dart';
import 'package:nereus_app/features/crm/domain/lead_board.dart';

void main() {
  group('comunas por región', () {
    test('la región del Pipeline solo trae sus comunas', () {
      final rows = communesOfPipelineRegion('METROPOLITANA');
      expect(rows, contains('Providencia'));
      expect(rows, isNot(contains('Valparaíso')));
      expect(communesOfPipelineRegion('ARICA_PARINACOTA'), contains('Arica'));
    });

    test('sin región no hay comunas', () {
      expect(communesOfPipelineRegion(''), isEmpty);
      expect(communesOfLeadRegion(null), isEmpty);
    });

    test('la región del prospecto equivale a la del Pipeline', () {
      expect(pipelineRegionOfLead('RM'), 'METROPOLITANA');
      expect(leadRegionOfPipeline('NUBLE'), 'XVI');
      expect(communesOfLeadRegion('V'), contains('Valparaíso'));
      expect(communesOfLeadRegion('V'), isNot(contains('Providencia')));
    });

    test('toda región del prospecto tiene comunas', () {
      for (final code in const [
        'XV', 'I', 'II', 'III', 'IV', 'V', 'RM', 'VI', //
        'VII', 'XVI', 'VIII', 'IX', 'XIV', 'X', 'XI', 'XII',
      ]) {
        expect(communesOfLeadRegion(code), isNotEmpty, reason: code);
      }
    });

    test('checkedCommune acepta la de la región y rechaza otra', () {
      final rm = communesOfLeadRegion('RM');
      expect(checkedCommune(rm, 'providencia'), 'Providencia');
      expect(checkedCommune(rm, 'Valparaíso'), isNull);
      expect(
        checkedCommune(rm, 'Valparaíso', saved: 'Valparaíso'),
        'Valparaíso',
      );
      expect(checkedCommune(rm, ''), '');
      expect(checkedCommune(const [], 'Libre'), 'Libre');
    });
  });

  test('el kanban de prospectos sigue el orden pedido', () {
    expect(
      [for (final c in LeadColumn.values) c.label],
      [
        'No contactado',
        'Sin acción',
        'Oportunidad',
        'Acción activa',
        'Acciones cerradas',
        'Archivar',
      ],
    );
  });
}
