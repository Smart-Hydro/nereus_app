part of 'prospectos_screen.dart';

/// Ayuda corta de columnas, estados y rango de fechas.
Future<void> _showProspectosHelp(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Cómo leer Prospectos'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const _HelpItem(
              title: 'Columnas',
              body:
                  'No contactado: aún no hay un contacto registrado. '
                  'Con requerimiento: el último requerimiento confirmó una necesidad. '
                  'Sin requerimiento: hubo contacto, pero por ahora no hay necesidad. '
                  'Convertido a oportunidad: tiene oportunidad abierta o ya es cliente. '
                  'Perdido/Archivado: cerrado sin avanzar.',
            ),
            const _HelpItem(
              title: 'Estados',
              body:
                  'En gestión muestra los prospectos que siguen abiertos. '
                  'Todos incluye también los cerrados.',
            ),
            const _HelpItem(
              title: 'Rango de fechas',
              body:
                  'Filtra por la fecha de creación del prospecto. Hoy, 7 días '
                  'y 30 días cuentan desde hoy. Limpiar vuelve a mostrar todas las fechas.',
            ),
            const _HelpItem(
              title: 'Exportar',
              body: 'Descarga un CSV con los prospectos visibles después de los filtros y del rango.',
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

/// Descarga el CSV en web. En otras plataformas (o si el navegador bloquea
/// la descarga) copia el texto al portapapeles y lo avisa.
Future<void> _exportLeads(BuildContext context, List<LeadItem> leads) async {
  final messenger = ScaffoldMessenger.of(context);
  final csv = leadsToCsv(leads);
  final stamp = LeadDateRange.isoDay(DateTime.now());
  var downloaded = false;
  if (kIsWeb) {
    try {
      saveQuoteBytes(
        filename: 'prospectos-$stamp.csv',
        bytes: utf8.encode(csv),
        mime: 'text/csv;charset=utf-8',
      );
      downloaded = true;
    } on Object {
      downloaded = false;
    }
  }
  if (downloaded) {
    messenger.showSnackBar(
      SnackBar(content: Text('CSV descargado (${leads.length} prospectos).')),
    );
    return;
  }
  await Clipboard.setData(ClipboardData(text: csv));
  messenger.showSnackBar(
    const SnackBar(
      content: Text(
        'No se pudo descargar el archivo. El CSV quedó copiado al portapapeles.',
      ),
    ),
  );
}
