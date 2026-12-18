part of 'nubox_import_dialog.dart';

class _Section extends StatelessWidget {
  const _Section({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: NereusTokens.spaceSm),
      child: Text(title, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

/// Dos columnas cuando hay espacio, una en el teléfono.
class _Grid extends StatelessWidget {
  const _Grid({required this.children, this.minWidth = 220});

  final List<Widget> children;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 12.0;
        final columns = constraints.maxWidth >= minWidth * 2 + gap ? 2 : 1;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

class _MoneyField extends StatefulWidget {
  const _MoneyField({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  State<_MoneyField> createState() => _MoneyFieldState();
}

class _MoneyFieldState extends State<_MoneyField> {
  @override
  Widget build(BuildContext context) {
    final value = double.tryParse(nuboxAmount(widget.controller.text));
    return TextField(
      controller: widget.controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: widget.label,
        helperText: value == null ? ' ' : NereusFormat.clp(value),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.color,
    required this.icon,
    required this.title,
    required this.lines,
    super.key,
  });

  final Color color;
  final IconData icon;
  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(NereusTokens.radiusSm),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(color: color, fontWeight: FontWeight.w700),
                ),
                for (final line in lines)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(line),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ClientField extends ConsumerWidget {
  const _ClientField({
    required this.value,
    required this.suggestion,
    required this.onChanged,
    this.deal,
  });

  final String? value;
  final NuboxClientSuggestion? suggestion;
  final OpportunityItem? deal;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clients =
        ref.watch(customerClientsProvider).value ?? const <ClientItem>[];
    final options = <String, String>{
      for (final client in clients) client.id: client.name,
    };
    final hint = suggestion;
    if (hint != null) {
      options.putIfAbsent(
        hint.clientId,
        () => hint.name.isEmpty ? 'Cliente sugerido' : hint.name,
      );
    }
    final dealClient = deal?.clientId;
    if (dealClient != null && dealClient.isNotEmpty) {
      options.putIfAbsent(dealClient, () => deal?.clientName ?? 'Cliente');
    }
    final selected = options.containsKey(value) ? value : null;
    final helper = hint != null
        ? 'Sugerido por RUT: ${hint.name}'
              '${hint.isProspect ? ' (prospecto)' : ''}.'
        : deal != null
        ? 'No encontramos el RUT del PDF. Se usa el cliente de la oportunidad.'
        : 'No encontramos el RUT del PDF. Elige el cliente.';
    return DropdownButtonFormField<String>(
      key: const Key('nubox-client'),
      isExpanded: true,
      // This Flutter SDK still reads `value` on DropdownButtonFormField.
      // ignore: deprecated_member_use
      value: selected,
      decoration: InputDecoration(labelText: 'Cliente', helperText: helper),
      items: [
        for (final entry in options.entries)
          DropdownMenuItem(value: entry.key, child: Text(entry.value)),
      ],
      onChanged: onChanged,
    );
  }
}

class _OpportunityField extends ConsumerWidget {
  const _OpportunityField({
    required this.clientId,
    required this.value,
    required this.onChanged,
  });

  final String? clientId;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deals =
        ref.watch(opportunitiesProvider()).value ?? const <OpportunityItem>[];
    final rows = [
      for (final deal in deals)
        if (clientId == null || clientId!.isEmpty || deal.clientId == clientId)
          deal,
    ];
    final selected = rows.any((deal) => deal.id == value) ? value : null;
    return DropdownButtonFormField<String?>(
      key: const Key('nubox-opportunity'),
      isExpanded: true,
      // This Flutter SDK still reads `value` on DropdownButtonFormField.
      // ignore: deprecated_member_use
      value: selected,
      decoration: const InputDecoration(
        labelText: 'Oportunidad',
        helperText:
            'Opcional: lígala para que la OC, el descuento y '
            'Derivar a Strøm usen esta cotización.',
      ),
      items: [
        const DropdownMenuItem(child: Text('Sin oportunidad')),
        for (final deal in rows)
          DropdownMenuItem(value: deal.id, child: Text(deal.title)),
      ],
      onChanged: onChanged,
    );
  }
}

class _LineCard extends StatelessWidget {
  const _LineCard({
    required this.index,
    required this.fields,
    required this.onExempt,
    required this.onRemove,
    super.key,
  });

  final int index;
  final _LineFields fields;
  final ValueChanged<bool> onExempt;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    const numbers = TextInputType.numberWithOptions(decimal: true);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(NereusTokens.radiusMd),
        border: Border.all(color: NereusTokens.hairline(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Línea ${index + 1}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              IconButton(
                tooltip: 'Quitar línea',
                icon: const Icon(Icons.delete_outline, size: 20),
                onPressed: onRemove,
              ),
            ],
          ),
          _Grid(
            minWidth: 150,
            children: [
              TextField(
                controller: fields.title,
                decoration: const InputDecoration(labelText: 'Título'),
              ),
              TextField(
                controller: fields.code,
                decoration: const InputDecoration(labelText: 'Código'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: fields.description,
            minLines: 1,
            maxLines: 5,
            decoration: const InputDecoration(labelText: 'Descripción'),
          ),
          const SizedBox(height: 12),
          _Grid(
            minWidth: 150,
            children: [
              TextField(
                controller: fields.quantity,
                keyboardType: numbers,
                decoration: const InputDecoration(labelText: 'Cantidad'),
              ),
              TextField(
                controller: fields.unit,
                decoration: const InputDecoration(labelText: 'Unidad'),
              ),
              TextField(
                controller: fields.unitPrice,
                keyboardType: numbers,
                decoration: const InputDecoration(labelText: 'Precio unitario'),
              ),
              TextField(
                controller: fields.total,
                keyboardType: numbers,
                decoration: const InputDecoration(labelText: 'Total línea'),
              ),
              TextField(
                controller: fields.discountAmount,
                keyboardType: numbers,
                decoration: const InputDecoration(labelText: r'Descuento $'),
              ),
              TextField(
                controller: fields.discountPercent,
                keyboardType: numbers,
                decoration: const InputDecoration(labelText: 'Descuento %'),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Exenta de IVA'),
            value: fields.exempt,
            onChanged: onExempt,
          ),
        ],
      ),
    );
  }
}
