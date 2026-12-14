import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/features/crm/providers/business_line_providers.dart';

/// No ocupa espacio cuando la sucursal no tiene líneas de negocio.
class BusinessLineField extends ConsumerWidget {
  const BusinessLineField({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lines =
        ref.watch(businessLinesProvider).value ?? const <BusinessLine>[];
    if (lines.isEmpty) return const SizedBox.shrink();
    return DropdownButtonFormField<String?>(
      isExpanded: true,
      initialValue: value,
      decoration: const InputDecoration(
        labelText: 'Línea de negocio (opcional)',
      ),
      items: [
        const DropdownMenuItem(child: Text('Sin línea')),
        for (final line in lines)
          DropdownMenuItem(value: line.id, child: Text(line.name)),
      ],
      onChanged: onChanged,
    );
  }
}

/// Pregunta la línea antes de crear un levantamiento. `null` = canceló.
Future<({String? id})?> showBusinessLineDialog(BuildContext context) {
  String? selected;
  return showDialog<({String? id})>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Nuevo levantamiento'),
      content: SizedBox(
        width: 360,
        child: BusinessLineField(
          value: selected,
          onChanged: (value) => selected = value,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, (id: selected)),
          child: const Text('Continuar'),
        ),
      ],
    ),
  );
}
