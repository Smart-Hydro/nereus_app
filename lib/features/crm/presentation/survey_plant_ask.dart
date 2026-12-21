import 'package:flutter/material.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/features/crm/presentation/lead_plant_field.dart';

/// Registra un levantamiento y, si la empresa tiene varias plantas y el
/// prospecto no eligió una, pregunta cuál en vez de fallar.
///
/// [open] recibe la planta elegida (`null` la primera vez, para que el API use
/// la del prospecto o la única que haya). Devuelve `null` si la persona cancela.
Future<T?> openWithPlantAsk<T>(
  BuildContext context, {
  required String? clientId,
  required Future<T> Function(String? plantId) open,
}) async {
  try {
    return await open(null);
  } on ApiError catch (error) {
    final needsPlant = (error.fields['plant'] ?? const []).isNotEmpty;
    if (!needsPlant || clientId == null || !context.mounted) rethrow;
    final plantId = await _askPlant(context, clientId);
    if (plantId == null) return null;
    return open(plantId);
  }
}

Future<String?> _askPlant(BuildContext context, String clientId) {
  return showDialog<String>(
    context: context,
    builder: (_) => _PlantDialog(clientId: clientId),
  );
}

class _PlantDialog extends StatefulWidget {
  const _PlantDialog({required this.clientId});

  final String clientId;

  @override
  State<_PlantDialog> createState() => _PlantDialogState();
}

class _PlantDialogState extends State<_PlantDialog> {
  String? _plantId;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('¿De qué planta es el levantamiento?'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'La empresa tiene varias plantas. Elige una para registrar el '
              'levantamiento.',
            ),
            const SizedBox(height: 12),
            PlantField(
              clientId: widget.clientId,
              value: _plantId,
              required: true,
              onChanged: (id) => setState(() => _plantId = id),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _plantId == null
              ? null
              : () => Navigator.pop(context, _plantId),
          child: const Text('Registrar'),
        ),
      ],
    );
  }
}
