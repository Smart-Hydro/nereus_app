import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

/// Falla al tomar la ubicación del dispositivo; el mensaje se muestra tal cual.
class LocationFailure implements Exception {
  const LocationFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

typedef DeviceLocator = Future<({double lat, double lng})> Function();

/// Lee el GPS del dispositivo (o la ubicación del navegador en la web). Se
/// puede reemplazar en los tests.
final deviceLocationProvider = Provider<DeviceLocator>((ref) => _locate);

Future<({double lat, double lng})> _locate() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const LocationFailure(
      'La ubicación del dispositivo está apagada. Actívala e inténtalo otra vez.',
    );
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever) {
    throw const LocationFailure(
      'No hay permiso para usar tu ubicación. Permítelo en el navegador o '
      'en los ajustes, o escribe las coordenadas a mano.',
    );
  }
  try {
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
    return (lat: position.latitude, lng: position.longitude);
  } on Object {
    throw const LocationFailure(
      'No pudimos obtener tu ubicación. Acércate a un lugar abierto e '
      'inténtalo otra vez, o escribe las coordenadas a mano.',
    );
  }
}
