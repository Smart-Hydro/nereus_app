part of 'prospectos_screen.dart';

/// Filtro por fecha de creación: presets, rango personalizado y limpiar.
class _DateRangeBar extends StatelessWidget {
  const _DateRangeBar({
    required this.range,
    required this.today,
    required this.onChanged,
  });

  final LeadDateRange range;
  final DateTime today;
  final ValueChanged<LeadDateRange> onChanged;

  Future<void> _pick(BuildContext context, {required bool isFrom}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: (isFrom ? range.from : range.to) ?? today,
      firstDate: DateTime(2020),
      lastDate: today.add(const Duration(days: 366)),
      helpText: isFrom ? 'Creados desde' : 'Creados hasta',
      confirmText: 'Aplicar',
      cancelText: 'Cancelar',
    );
    if (picked == null) return;
    var from = isFrom
        ? DateTime(picked.year, picked.month, picked.day)
        : range.from;
    var to = isFrom
        ? range.to
        : DateTime(picked.year, picked.month, picked.day);
    // Un extremo nunca queda después del otro.
    if (from != null && to != null && from.isAfter(to)) {
      if (isFrom) {
        to = from;
      } else {
        from = to;
      }
    }
    onChanged(LeadDateRange(from: from, to: to));
  }

  @override
  Widget build(BuildContext context) {
    final selected = range.matchingPreset(today);
    final from = range.from;
    final to = range.to;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final preset in LeadDatePreset.values)
          Tooltip(
            message: 'Creados en los últimos ${preset.label.toLowerCase()}',
            child: FilterPill(
              label: preset.label,
              selected: selected == preset,
              onTap: () => onChanged(LeadDateRange.preset(preset, today)),
            ),
          ),
        OutlinedButton.icon(
          onPressed: () => _pick(context, isFrom: true),
          icon: const Icon(Icons.calendar_today_outlined, size: 14),
          style: _compactButton,
          label: Text(
            from == null ? 'Desde' : 'Desde ${NereusFormat.dateOf(from)}',
          ),
        ),
        OutlinedButton.icon(
          onPressed: () => _pick(context, isFrom: false),
          icon: const Icon(Icons.event_outlined, size: 14),
          style: _compactButton,
          label: Text(
            to == null ? 'Hasta' : 'Hasta ${NereusFormat.dateOf(to)}',
          ),
        ),
        if (!range.isAll)
          TextButton.icon(
            onPressed: () => onChanged(LeadDateRange.all),
            icon: const Icon(Icons.close_rounded, size: 14),
            style: _compactButton,
            label: const Text('Limpiar'),
          ),
      ],
    );
  }
}

const _compactButton = ButtonStyle(
  minimumSize: WidgetStatePropertyAll(Size(0, 32)),
  visualDensity: VisualDensity.compact,
);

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
