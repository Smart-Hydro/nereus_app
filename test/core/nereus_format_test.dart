import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/format/nereus_format.dart';

void main() {
  group('fechas', () {
    test('ISO con zona se muestra en hora de Santiago', () {
      expect(
        NereusFormat.dateTime('2026-12-15T11:18:07.598483-03:00'),
        '15-12-2026 11:18',
      );
      // Invierno: UTC-4.
      expect(NereusFormat.dateTime('2026-07-01T12:00:00Z'), '01-07-2026 08:00');
      // Verano: UTC-3.
      expect(NereusFormat.dateTime('2026-12-15T12:00:00Z'), '15-12-2026 09:00');
    });

    test('cambio de hora de septiembre 2026', () {
      expect(NereusFormat.dateTime('2026-09-06T03:59:00Z'), '05-09-2026 23:59');
      expect(NereusFormat.dateTime('2026-09-06T04:00:00Z'), '06-09-2026 01:00');
    });

    test('la medianoche UTC cae el día anterior en Santiago', () {
      expect(NereusFormat.date('2026-12-15T01:00:00Z'), '14-12-2026');
    });

    test('fecha sola no se desplaza ni muestra hora', () {
      expect(NereusFormat.date('2026-12-30'), '30-12-2026');
      expect(NereusFormat.dateTime('2026-12-30'), '30-12-2026');
    });

    test('DateTime absoluto y hora sola', () {
      final instant = DateTime.utc(2026, 12, 15, 14, 5);
      expect(NereusFormat.dateTime(instant), '15-12-2026 11:05');
      expect(NereusFormat.time(instant), '11:05');
    });

    test('vacío, nulo y texto no fecha', () {
      expect(NereusFormat.date(null), '—');
      expect(NereusFormat.date(''), '—');
      expect(NereusFormat.date('pronto'), 'pronto');
    });

    test('fechas ISO dentro de texto libre', () {
      expect(
        NereusFormat.embedded('Enviada el 2026-12-15T11:18:07.598483-03:00 a Ana'),
        'Enviada el 15-12-2026 11:18 a Ana',
      );
      expect(NereusFormat.embedded('Vence 2026-12-30.'), 'Vence 30-12-2026.');
    });
  });

  group('CLP', () {
    test('sin decimales y con punto de miles', () {
      expect(NereusFormat.clp(0), r'$0');
      expect(NereusFormat.clp(999), r'$999');
      expect(NereusFormat.clp(1234567.6), r'$1.234.568');
      expect(NereusFormat.clp(-4200000), r'-$4.200.000');
    });
  });
}
