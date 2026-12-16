part of 'prospectos_screen.dart';

class _EmptyProspectos extends StatelessWidget {
  const _EmptyProspectos({required this.onCreate});

  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: GlassCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sin prospectos',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Un prospecto es un contacto que todavía no es cliente. Después se califica y se pasa a la ficha.',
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
