part of 'prospectos_screen.dart';

/// Ayuda corta de columnas, estados y rango de fechas.
Future<void> _showProspectosHelp(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Cómo leer Prospectos'),
      content: const SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _HelpItem(
              title: 'Columnas',
              body:
                  'No contactado: aún no hay un contacto registrado. '
                  'Sin acción: hubo contacto, pero por ahora no hay necesidad. '
                  'Oportunidad: tiene oportunidad abierta o ya es cliente. '
                  'Acción activa: la última acción confirmó una necesidad. '
                  'Acciones cerradas: la acción se cerró y espera retroalimentación. '
                  'Archivar: cerrado sin avanzar.',
            ),
            _HelpItem(
              title: 'Estados',
              body:
                  'En gestión muestra los prospectos que siguen abiertos. '
                  'Todos incluye también los cerrados.',
            ),
            _HelpItem(
              title: 'Rango de fechas',
              body:
                  'Filtra por la fecha de creación del prospecto. Hoy, 7 días '
                  'y 30 días cuentan desde hoy. Limpiar vuelve a mostrar todas las fechas.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Entendido'),
        ),
      ],
    ),
  );
}

class _HelpItem extends StatelessWidget {
  const _HelpItem({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 2),
          Text(body, style: const TextStyle(fontSize: 13, height: 1.4)),
        ],
      ),
    );
  }
}
