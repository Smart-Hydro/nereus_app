import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/crm/domain/job_title.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

final jobTitlesProvider = FutureProvider.autoDispose<List<JobTitleItem>>(
  (ref) => ref.watch(crmRepositoryProvider).jobTitles(),
);

/// Cargo del prospecto: se elige del catálogo o se agrega uno nuevo.
class JobTitleField extends ConsumerWidget {
  const JobTitleField({
    super.key,
    required this.value,
    required this.currentName,
    required this.onChanged,
    this.errorText,
  });

  final String value;
  final String? currentName;
  final ValueChanged<String> onChanged;
  final String? errorText;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => const _NewJobTitleDialog(),
    );
    if (name == null || name.length < 2) return;
    try {
      final item = await ref.read(crmRepositoryProvider).createJobTitle(name);
      ref.invalidate(jobTitlesProvider);
      onChanged(item.id);
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(jobTitlesProvider).value ?? const <JobTitleItem>[];
    // El cargo guardado se muestra aunque el catálogo aún no llegue.
    final options = [
      if (value.isNotEmpty && !items.any((i) => i.id == value))
        JobTitleItem(id: value, name: currentName ?? 'Cargo actual'),
      ...items,
    ];
    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            key: ValueKey('job-$value-${options.length}'),
            isExpanded: true,
            initialValue: value,
            decoration: InputDecoration(
              labelText: 'Cargo',
              errorText: errorText,
            ),
            items: [
              const DropdownMenuItem(value: '', child: Text('Sin cargo')),
              for (final item in options)
                DropdownMenuItem(value: item.id, child: Text(item.name)),
            ],
            onChanged: (id) => onChanged(id ?? ''),
          ),
        ),
        IconButton(
          tooltip: 'Agregar cargo',
          onPressed: () => _add(context, ref),
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}

class _NewJobTitleDialog extends StatefulWidget {
  const _NewJobTitleDialog();

  @override
  State<_NewJobTitleDialog> createState() => _NewJobTitleDialogState();
}

class _NewJobTitleDialogState extends State<_NewJobTitleDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() => Navigator.pop(context, _name.text.trim());

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nuevo cargo'),
      content: TextField(
        controller: _name,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Nombre del cargo'),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Agregar')),
      ],
    );
  }
}
