import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Comparador de goldens que tolera diferencias pequeñas de rasterizado entre
/// plataformas (Windows, macOS y Linux dibujan las fuentes con matices
/// distintos). Una regresión de layout supera ampliamente este margen.
class TolerantGoldenComparator extends LocalFileComparator {
  TolerantGoldenComparator(super.testFile, {this.tolerance = defaultTolerance});

  /// Fracción de píxeles distintos que se acepta (0.03 = 3 %).
  static const double defaultTolerance = 0.03;

  final double tolerance;

  /// Reemplaza el comparador activo por uno tolerante en la misma carpeta.
  static void install({double tolerance = defaultTolerance}) {
    final current = goldenFileComparator;
    if (current is! LocalFileComparator) return;
    goldenFileComparator = TolerantGoldenComparator(
      Uri.parse('${current.basedir}/_.dart'),
      tolerance: tolerance,
    );
  }

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (result.passed || result.diffPercent <= tolerance) return true;
    final error = await generateFailureOutput(result, golden, basedir);
    throw FlutterError(error);
  }
}
