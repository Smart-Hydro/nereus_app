import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/crm/domain/contact_channel.dart';
import 'package:nereus_app/features/crm/domain/lead_board.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

final contactChannelsProvider =
    FutureProvider.autoDispose<List<ContactChannelItem>>(
      (ref) => ref.watch(crmRepositoryProvider).contactChannels(),
    );

/// Pide el nombre de un canal nuevo, lo crea y lo deja elegido.
Future<void> addContactChannel(
  BuildContext context,
  WidgetRef ref,
  ValueChanged<String> onChanged,
) async {
  final name = await showDialog<String>(
    context: context,
    builder: (context) => const _NewChannelDialog(),
  );
  if (name == null || name.length < 2) return;
  try {
    final item = await ref
        .read(crmRepositoryProvider)
        .createContactChannel(name);
    ref.invalidate(contactChannelsProvider);
    onChanged(item.code);
  } on Object catch (error) {
    if (context.mounted) showFriendlyError(context, error);
  }
}

/// Canal del contacto: los cuatro base más los que crea la sucursal.
class ContactChannelField extends ConsumerWidget {
  const ContactChannelField({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final String value;
  final ValueChanged<String> onChanged;

  Future<void> _add(BuildContext context, WidgetRef ref) =>
      addContactChannel(context, ref, onChanged);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final custom =
        ref.watch(contactChannelsProvider).value ??
        const <ContactChannelItem>[];
    final options = <(String, String)>[
      for (final entry in contactChannelLabels.entries)
        (entry.key, entry.value),
      for (final item in custom) (item.code, item.name),
    ];
    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            key: ValueKey('channel-$value-${options.length}'),
            isExpanded: true,
            initialValue: options.any((o) => o.$1 == value) ? value : null,
            decoration: const InputDecoration(labelText: 'Canal del contacto'),
            items: [
              for (final (code, name) in options)
                DropdownMenuItem(value: code, child: Text(name)),
            ],
            onChanged: (code) {
              if (code != null) onChanged(code);
            },
          ),
        ),
        IconButton(
          tooltip: 'Agregar canal',
          onPressed: () => _add(context, ref),
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}

class _NewChannelDialog extends StatefulWidget {
  const _NewChannelDialog();

  @override
  State<_NewChannelDialog> createState() => _NewChannelDialogState();
}

class _NewChannelDialogState extends State<_NewChannelDialog> {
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
      title: const Text('Nuevo canal'),
      content: TextField(
        controller: _name,
        autofocus: true,
        maxLength: 60,
        decoration: const InputDecoration(
          labelText: 'Nombre del canal',
          hintText: 'Ej.: WhatsApp, Visita en terreno',
        ),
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
