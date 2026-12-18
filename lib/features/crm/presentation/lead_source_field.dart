import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/presentation/lead_source_editor.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

const _newSourceValue = '__nuevo_origen__';

/// Selector de origen del catálogo. Solo ofrece orígenes activos. Con
/// [canCreate] (líder) agrega "+ Nuevo origen", que crea y selecciona.
class LeadSourceField extends ConsumerWidget {
  const LeadSourceField({
    super.key,
    required this.value,
    required this.onChanged,
    required this.canCreate,
  });

  /// Id de la fuente elegida; vacío = sin origen.
  final String value;
  final ValueChanged<String> onChanged;
  final bool canCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sources = ref.watch(leadSourcesProvider).value ?? const [];
    final active = [
      for (final s in sources)
        if (s.isActive) s,
    ];
    // Un origen desactivado que ya tiene el prospecto se mantiene visible.
    final current = sources.where((s) => s.id == value && !s.isActive);
    final options = [...active, ...current];
    final selected = options.any((s) => s.id == value) ? value : '';
    return DropdownButtonFormField<String>(
      isExpanded: true,
      // This Flutter SDK still reads `value` on DropdownButtonFormField.
      // ignore: deprecated_member_use
      value: selected,
      decoration: const InputDecoration(labelText: 'Origen'),
      items: [
        const DropdownMenuItem(value: '', child: Text('Sin origen')),
        for (final source in options)
          DropdownMenuItem(
            value: source.id,
            child: Text(
              source.isActive ? source.name : '${source.name} (inactivo)',
            ),
          ),
        if (canCreate)
          const DropdownMenuItem(
            value: _newSourceValue,
            child: Text('+ Nuevo origen'),
          ),
      ],
      onChanged: (picked) async {
        if (picked == null) return;
        if (picked != _newSourceValue) {
          onChanged(picked);
          return;
        }
        final created = await showLeadSourceEditor(context);
        if (created != null) onChanged(created.id);
      },
    );
  }
}
