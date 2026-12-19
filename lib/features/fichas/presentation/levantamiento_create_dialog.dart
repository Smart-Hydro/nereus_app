import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/crm/domain/lead_links.dart';
import 'package:nereus_app/features/crm/presentation/business_line_field.dart';
import 'package:nereus_app/features/crm/presentation/lead_company_field.dart';
import 'package:nereus_app/features/crm/presentation/lead_plant_field.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/providers/fichas_provider.dart';

/// Pide empresa y planta, crea el levantamiento y abre el formulario.
Future<void> startLevantamiento(
  BuildContext context, {
  String? title,
  List<LevantamientoQuestion>? questions,

  /// Si se pasan, la persona elige la plantilla dentro del diálogo.
  List<LevantamientoTemplate> templates = const [],
}) async {
  final created = await showDialog<Levantamiento>(
    context: context,
    builder: (context) => _LevantamientoDialog(
      title: title,
      questions: questions,
      templates: templates,
    ),
  );
  if (created == null || !context.mounted) return;
  showFriendlyOk(context, 'Formulario listo para terreno');
  context.go('/levantamientos/fill/${created.id}');
}

class _LevantamientoDialog extends ConsumerStatefulWidget {
  const _LevantamientoDialog({
    required this.title,
    required this.questions,
    required this.templates,
  });

  final String? title;
  final List<LevantamientoQuestion>? questions;
  final List<LevantamientoTemplate> templates;

  @override
  ConsumerState<_LevantamientoDialog> createState() =>
      _LevantamientoDialogState();
}

class _LevantamientoDialogState extends ConsumerState<_LevantamientoDialog> {
  CompanyOption? _company;
  LevantamientoTemplate? _template;
  String? _plantId;
  String? _businessLineId;
  var _errors = const <String, String>{};
  String? _error;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.title == null && widget.templates.isNotEmpty) {
      _template = widget.templates.first;
    }
  }

  String get _title => widget.title ?? _template?.name ?? 'Levantamiento';

  List<LevantamientoQuestion> get _questions =>
      widget.questions ?? _template?.questions ?? const [];

  Future<void> _save() async {
    final company = _company;
    final plantId = _plantId;
    if (widget.title == null && _template == null) {
      setState(() => _error = 'Elige la plantilla.');
      return;
    }
    if (company == null || plantId == null) {
      setState(() {
        _error = null;
        _errors = {
          if (company == null) 'client': 'Elige la empresa.',
          if (company != null) 'plant': 'Elige la planta.',
        };
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _errors = const {};
    });
    try {
      final created = await ref
          .read(levantamientoRepositoryProvider)
          .publish(
            title: _title,
            questions: _questions,
            clientId: company.id,
            plantId: plantId,
            businessLineId: _businessLineId,
          );
      ref.invalidate(levantamientosProvider);
      if (mounted) Navigator.pop(context, created);
    } on Object catch (error) {
      if (!mounted) return;
      final fields = error is ApiError
          ? error.fields
          : const <String, List<String>>{};
      setState(() {
        _busy = false;
        _errors = {
          for (final key in const ['client', 'plant'])
            if (fields[key] case final messages?) key: messages.first,
        };
        _error = _errors.isEmpty ? userFacingErrorMessage(error) : null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final company = _company;
    return AlertDialog(
      title: const Text('Nuevo levantamiento'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.title != null)
                Text(widget.title!)
              else
                DropdownButtonFormField<LevantamientoTemplate>(
                  isExpanded: true,
                  initialValue: _template,
                  decoration: const InputDecoration(labelText: 'Plantilla *'),
                  items: [
                    for (final template in widget.templates)
                      DropdownMenuItem(
                        value: template,
                        child: Text(
                          '${template.name} · '
                          '${template.questions.length} preguntas',
                        ),
                      ),
                  ],
                  onChanged: (value) => setState(() => _template = value),
                ),
              const SizedBox(height: 12),
              CompanyField(
                label: 'Empresa *',
                name: company?.name,
                helperText: 'Puede ser cliente o prospecto.',
                errorText: _errors['client'],
                onChanged: (value) => setState(() {
                  // Elegir de nuevo la misma empresa no borra la planta.
                  if (value?.id != _company?.id) _plantId = null;
                  _company = value;
                  _errors = const {};
                }),
              ),
              if (company != null) ...[
                const SizedBox(height: 12),
                PlantField(
                  key: ValueKey(company.id),
                  clientId: company.id,
                  value: _plantId,
                  required: true,
                  errorText: _errors['plant'],
                  onChanged: (value) => setState(() {
                    _plantId = value;
                    _errors = const {};
                  }),
                ),
              ],
              const SizedBox(height: 12),
              BusinessLineField(
                value: _businessLineId,
                onChanged: (value) => _businessLineId = value,
              ),
              if (_error case final message?) ...[
                const SizedBox(height: 12),
                Text(
                  message,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: const Text('Crear levantamiento'),
        ),
      ],
    );
  }
}
