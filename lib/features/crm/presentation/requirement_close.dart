import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/features/crm/providers/crm_refresh.dart';
import 'package:nereus_app/features/crm/providers/lead_records_providers.dart';

const closeResultLabels = {'procede': 'Procede', 'no_procede': 'No procede'};

/// Cierra un requerimiento. Devuelve `procede`, `no_procede` o `null` si se
/// canceló. Si el API falla, el diálogo conserva lo escrito.
Future<String?> showCloseRequirementDialog(
  BuildContext context, {
  required String leadId,
  required String requirementId,
  String? initialResult,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _CloseDialog(
      leadId: leadId,
      requirementId: requirementId,
      initialResult: initialResult,
    ),
  );
}

class _CloseDialog extends ConsumerStatefulWidget {
  const _CloseDialog({
    required this.leadId,
    required this.requirementId,
    this.initialResult,
  });

  final String? initialResult;
  final String leadId;
  final String requirementId;

  @override
  ConsumerState<_CloseDialog> createState() => _CloseDialogState();
}

class _CloseDialogState extends ConsumerState<_CloseDialog> {
  final _reason = TextEditingController();
  late String? _result = widget.initialResult;
  var _tried = false;
  var _saving = false;
  Object? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final result = _result;
    final reason = _reason.text.trim();
    setState(() => _tried = true);
    if (result == null || reason.isEmpty) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(leadRecordsRepositoryProvider)
          .closeRequirement(
            leadId: widget.leadId,
            requirementId: widget.requirementId,
            result: result,
            reason: reason,
          );
      if (!mounted) return;
      refreshCrm(ref);
      Navigator.pop(context, result);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final danger = Theme.of(context).colorScheme.error;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: const Text('Cerrar acción'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final entry in closeResultLabels.entries)
                      ChoiceChip(
                        label: Text(entry.value),
                        selected: _result == entry.key,
                        onSelected: (_) => setState(() => _result = entry.key),
                      ),
                  ],
                ),
                if (_tried && _result == null)
                  Text(
                    'Elige un resultado',
                    style: TextStyle(color: danger, fontSize: 12),
                  ),
                const SizedBox(height: 12),
                TextField(
                  controller: _reason,
                  autofocus: widget.initialResult != null,
                  maxLines: 3,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Motivo',
                    errorText: _tried && _reason.text.trim().isEmpty
                        ? 'Escribe el motivo'
                        : null,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    userFacingErrorMessage(_error!),
                    style: TextStyle(color: danger),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Guardando...' : 'Cerrar acción'),
          ),
        ],
      ),
    );
  }
}
