import 'package:flutter/material.dart';

/// Aviso cuando la API no confirmó una preferencia. El cambio sigue aplicado
/// en este navegador y se reintenta al cargar la sesión.
void showPrefsSaveError(BuildContext context) {
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    const SnackBar(
      content: Text(
        'No se pudo guardar en el servidor. El cambio queda solo en este '
        'navegador y se reintentará al volver a cargar la sesión.',
      ),
    ),
  );
}
