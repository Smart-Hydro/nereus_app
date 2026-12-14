import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/features/crm/domain/lead_links.dart';
import 'package:nereus_app/features/crm/providers/lead_company_providers.dart';

/// Plantas de la empresa elegida. Usar `key: ValueKey(clientId)`.
class PlantField extends ConsumerStatefulWidget {
  const PlantField({
    super.key,
    required this.clientId,
    required this.value,
    required this.onChanged,
    this.errorText,
    this.required = false,
  });

  final String clientId;
  final String? value;
  final ValueChanged<String?> onChanged;
  final String? errorText;

  /// Quita "Sin planta" y elige sola la única planta.
  final bool required;

  @override
  ConsumerState<PlantField> createState() => _PlantFieldState();
}

class _PlantFieldState extends ConsumerState<PlantField> {
  List<PlantOption> _plants = const [];
  var _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final plants = await ref
          .read(leadCompanyRepositoryProvider)
          .plants(widget.clientId);
      if (!mounted) return;
      setState(() {
        _plants = plants;
        _loading = false;
      });
      if (widget.required && widget.value == null && plants.length == 1) {
        widget.onChanged(plants.single.id);
      }
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = userFacingErrorMessage(error);
      });
    }
  }

  Future<void> _create() async {
    var name = '';
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nueva planta'),
        content: TextField(
          autofocus: true,
          onChanged: (value) => name = value,
          decoration: const InputDecoration(labelText: 'Nombre de la planta'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Crear'),
          ),
        ],
      ),
    );
    if (accepted != true || name.trim().isEmpty || !mounted) return;
    try {
      final plant = await ref
          .read(leadCompanyRepositoryProvider)
          .createPlant(clientId: widget.clientId, name: name.trim());
      if (!mounted) return;
      setState(() {
        _plants = [..._plants, plant];
        _error = null;
      });
      widget.onChanged(plant.id);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = userFacingErrorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final known = _plants.any((plant) => plant.id == widget.value);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: DropdownButtonFormField<String?>(
            key: ValueKey('${widget.value}-${_plants.length}'),
            isExpanded: true,
            // This Flutter SDK still reads `value` on DropdownButtonFormField.
            // ignore: deprecated_member_use
            value: known ? widget.value : null,
            decoration: InputDecoration(
              labelText: widget.required ? 'Planta *' : 'Planta',
              helperText: _loading ? 'Cargando plantas…' : null,
              errorText: widget.errorText ?? _error,
            ),
            items: [
              if (!widget.required)
                const DropdownMenuItem(value: null, child: Text('Sin planta')),
              for (final plant in _plants)
                DropdownMenuItem(value: plant.id, child: Text(plant.name)),
            ],
            onChanged: _loading ? null : widget.onChanged,
          ),
        ),
        IconButton(
          tooltip: 'Nueva planta',
          onPressed: _create,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}
