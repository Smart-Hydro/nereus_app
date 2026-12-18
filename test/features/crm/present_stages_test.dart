import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';

void main() {
  test('el pipeline oculta programación y pone Ganada tras el cierre', () {
    const names = [
      ('Prospección', false),
      ('Captación', false),
      ('Cotización', false),
      ('Negociación/Cierre', false),
      ('Reunión técnico-comercial', false),
      ('Reunión de programación', false),
      ('Ganada', true),
      ('Perdida', false),
    ];
    final stages = presentStages([
      for (var i = 0; i < names.length; i++)
        OpportunityStageItem(
          id: '$i',
          name: names[i].$1,
          order: i,
          isWon: names[i].$2,
          isClosed: i >= 6,
        ),
    ]);
    final visible = [
      for (final s in stages)
        if (s.isVisible) s.name,
    ];
    expect(visible, [
      'Prospección',
      'Cotización',
      'Negociación/Cierre',
      'Ganada',
      'Reunión técnico-comercial',
      'Perdida',
    ]);
  });
}
