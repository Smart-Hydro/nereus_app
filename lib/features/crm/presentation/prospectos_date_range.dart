part of 'prospectos_screen.dart';

/// Rango por fecha de creación en un solo botón: presets, personalizado y
/// "todas las fechas".
class _DateRangeButton extends StatelessWidget {
  const _DateRangeButton({
    required this.range,
    required this.today,
    required this.onChanged,
  });

  final LeadDateRange range;
  final DateTime today;
  final ValueChanged<LeadDateRange> onChanged;

  Future<DateTime?> _pick(
    BuildContext context,
    DateTime? initial,
    String help,
  ) => showDatePicker(
    context: context,
    initialDate: initial ?? today,
    firstDate: DateTime(2020),
    lastDate: today.add(const Duration(days: 366)),
    helpText: help,
    confirmText: 'Aplicar',
    cancelText: 'Cancelar',
  );

  Future<void> _custom(BuildContext context) async {
    final from = await _pick(context, range.from, 'Creados desde');
    if (from == null || !context.mounted) return;
    final to = await _pick(context, range.to ?? from, 'Creados hasta');
    if (to == null) return;
    var a = DateTime(from.year, from.month, from.day);
    var b = DateTime(to.year, to.month, to.day);
    if (a.isAfter(b)) (a, b) = (b, a);
    onChanged(LeadDateRange(from: a, to: b));
  }

  @override
  Widget build(BuildContext context) {
    final selected = range.matchingPreset(today);
    return MenuAnchor(
      menuChildren: [
        for (final preset in LeadDatePreset.values)
          MenuItemButton(
            leadingIcon: Icon(
              selected == preset ? Icons.check : null,
              size: 16,
            ),
            onPressed: () => onChanged(LeadDateRange.preset(preset, today)),
            child: Text(
              preset == LeadDatePreset.all ? 'Todas las fechas' : preset.label,
            ),
          ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.date_range_outlined, size: 16),
          onPressed: () => _custom(context),
          child: const Text('Personalizado…'),
        ),
      ],
      builder: (context, controller, _) => OutlinedButton.icon(
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        icon: const Icon(Icons.calendar_today_outlined, size: 14),
        style: const ButtonStyle(
          minimumSize: WidgetStatePropertyAll(Size(0, 40)),
        ),
        label: Text(range.isAll ? 'Fechas' : range.label),
      ),
    );
  }
}

/// Estado vacío cuando ningún prospecto cae dentro del rango elegido.
class _RangeEmpty extends StatelessWidget {
  const _RangeEmpty({required this.range, required this.onClear});

  final LeadDateRange range;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_busy_outlined, size: 32, color: muted),
            const SizedBox(height: 12),
            Text(
              'No hay prospectos creados en este rango',
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              '${range.label}. Prueba otro rango o quita el filtro de fechas.',
              style: TextStyle(fontSize: 13, color: muted),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onClear,
              icon: const Icon(Icons.close_rounded, size: 16),
              label: const Text('Quitar rango'),
            ),
          ],
        ),
      ),
    );
  }
}
