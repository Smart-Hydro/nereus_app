part of 'prospectos_screen.dart';

class _EmptyProspectos extends StatelessWidget {
  const _EmptyProspectos({required this.onCreate});

  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                KildeIcons.requirement,
                size: 40,
                color: Theme.of(context).brightness == Brightness.dark
                    ? NereusTokens.darkMuted
                    : NereusTokens.inkMuted,
              ),
              const SizedBox(height: 12),
              Text(
                'Sin prospectos',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Un prospecto es un contacto que todavía no es cliente. '
                'Después se califica y se pasa a la ficha.',
                textAlign: TextAlign.center,
              ),
              if (onCreate != null) ...[
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: onCreate,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Nuevo prospecto'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
