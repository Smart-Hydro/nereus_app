part of 'prospectos_screen.dart';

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
