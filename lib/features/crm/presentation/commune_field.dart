import 'package:flutter/material.dart';

/// Comuna a elegir entre las de la región seleccionada.
///
/// Sin región no hay lista: el campo queda deshabilitado. Si la región cambia,
/// quien lo usa vacía la comuna (ver `matchCommune`).
class CommuneField extends StatelessWidget {
  const CommuneField({
    required this.controller,
    required this.options,
    this.errorText,
    super.key,
  });

  final TextEditingController controller;

  /// Comunas de la región elegida; vacío si aún no hay región.
  final List<String> options;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final enabled = options.isNotEmpty;
    return DropdownMenu<String>(
      // Una región distinta es otra lista: se reconstruye el menú.
      key: ValueKey('commune-${options.length}-${options.firstOrNull}'),
      controller: controller,
      expandedInsets: EdgeInsets.zero,
      enabled: enabled,
      enableFilter: true,
      requestFocusOnTap: true,
      label: const Text('Comuna'),
      hintText: enabled ? null : 'Elige primero la región',
      errorText: errorText,
      menuHeight: 280,
      dropdownMenuEntries: [
        for (final option in options)
          DropdownMenuEntry(value: option, label: option),
      ],
    );
  }
}
