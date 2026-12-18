import 'package:flutter/material.dart';

/// Pantalla que reemplaza a la app cuando el build de release no definió la
/// URL de la API. Evita conectarse a producción sin que nadie lo haya pedido.
class MissingApiBaseApp extends StatelessWidget {
  const MissingApiBaseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Falta configurar la URL de la API',
                    key: Key('missing-api-base-title'),
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Este build no definió NEREUS_API_BASE, así que no se '
                    'conecta a ningún servidor. Vuelve a compilar con '
                    '--dart-define=NEREUS_API_BASE=https://gateway.smarthydro.app/api '
                    '(o la URL del entorno que corresponda).',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
