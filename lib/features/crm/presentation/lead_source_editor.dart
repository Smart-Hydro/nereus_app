import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/crm_refresh.dart';

/// Colores sobrios para distinguir orígenes.
const leadSourceColors = <String>[
  '#1890ff',
  '#0F766E',
  '#193665',
  '#D97706',
  '#638110',
  '#DC2626',
];

/// Crea (sin [initial]) o edita una fuente de lead. Devuelve la fuente guardada
/// o null si se cancela. El API rechaza nombres repetidos en la sucursal.
Future<LeadSourceItem?> showLeadSourceEditor(
  BuildContext context, {
  LeadSourceItem? initial,
}) {
  return showDialog<LeadSourceItem>(
    context: context,
    builder: (_) => _LeadSourceEditor(initial: initial),
  );
}

class _LeadSourceEditor extends ConsumerStatefulWidget {
  const _LeadSourceEditor({this.initial});

  final LeadSourceItem? initial;

  @override
  ConsumerState<_LeadSourceEditor> createState() => _LeadSourceEditorState();
}

class _LeadSourceEditorState extends ConsumerState<_LeadSourceEditor> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late String _color = widget.initial?.color ?? leadSourceColors.first;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Escribe un nombre para el origen.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repo = ref.read(crmRepositoryProvider);
      final initial = widget.initial;
      final saved = initial == null
          ? await repo.createLeadSource(name: name, color: _color)
          : await repo.updateLeadSource(
              id: initial.id,
              name: name,
              color: _color,
            );
      refreshCrm(ref);
      if (mounted) Navigator.of(context).pop(saved);
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = userFacingErrorMessage(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initial == null ? 'Nuevo origen' : 'Editar origen'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              autofocus: widget.initial == null,
              maxLength: 100,
              decoration: InputDecoration(
                labelText: 'Nombre',
                errorText: _error,
              ),
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 8),
            const Text('Color', style: TextStyle(fontSize: 12)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final hex in leadSourceColors)
                  _ColorDot(
                    hex: hex,
                    selected: hex == _color,
                    onTap: () => setState(() => _color = hex),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Guardando…' : 'Guardar'),
        ),
      ],
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    required this.hex,
    required this.selected,
    required this.onTap,
  });

  final String hex;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = colorFromHex(hex);
    return Semantics(
      button: true,
      selected: selected,
      label: 'Color $hex',
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? NereusTokens.navy : Colors.transparent,
              width: 2,
            ),
          ),
        ),
      ),
    );
  }
}
