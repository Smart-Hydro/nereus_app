import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/home/presentation/home_shell.dart';

void main() {
  test('la sección Kilde sigue el orden de Menu Kilde', () {
    expect(
      [
        for (final dest in shellDestinations)
          if (dest.section == 'Kilde') dest.label,
      ],
      [
        'Prospectos',
        'Levantamientos',
        'Cotizaciones',
        'Cliente',
        'Pipeline',
        'Indicadores',
        'Equipo',
        'Consulta',
        'Fichas',
        'Renovaciones',
        'Motivos',
      ],
    );
  });

  test('cada destino resuelve a su propio índice', () {
    for (var i = 0; i < shellDestinations.length; i++) {
      final path = shellDestinations[i].path;
      expect(destinationIndexFor(path), i, reason: path);
    }
  });

  test('las barras compactas conservan sus destinos', () {
    List<String> paths(List<int> indexes) => [
      for (final i in indexes) shellDestinations[i].path,
    ];
    expect(paths(mobileDestinations), [
      '/home',
      '/devices',
      '/pipeline',
      '/clients',
      '/profile',
    ]);
    expect(paths(railDestinations), [
      '/home',
      '/devices',
      '/prospectos',
      '/clients',
      '/pipeline',
      '/fichas',
      '/tickets',
    ]);
  });
}
