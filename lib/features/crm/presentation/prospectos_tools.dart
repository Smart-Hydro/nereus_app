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

enum _ExportFormat { xlsx, pdf }

/// Menú "Exportar" con Excel y PDF. Exporta lo que se ve: el rango, la
/// búsqueda y los filtros activos.
class _ExportButton extends StatelessWidget {
  const _ExportButton({required this.enabled, required this.onExport});

  final bool enabled;
  final Future<void> Function(_ExportFormat format) onExport;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icon(Icons.table_chart_outlined, size: 16),
          onPressed: enabled ? () => onExport(_ExportFormat.xlsx) : null,
          child: const Text('Excel (.xlsx)'),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
          onPressed: enabled ? () => onExport(_ExportFormat.pdf) : null,
          child: const Text('PDF'),
        ),
      ],
      builder: (context, controller, _) => OutlinedButton.icon(
        onPressed: enabled
            ? () => controller.isOpen ? controller.close() : controller.open()
            : null,
        icon: const Icon(KildeIcons.export, size: 16),
        style: const ButtonStyle(
          minimumSize: WidgetStatePropertyAll(Size(0, 40)),
        ),
        label: const Text('Exportar'),
      ),
    );
  }
}

/// Genera el archivo y lo descarga. En web baja directo; en otras
/// plataformas avisa, porque aún no se guarda en disco.
Future<void> _saveReport(
  BuildContext context,
  Report report,
  _ExportFormat format,
) async {
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(
    SnackBar(content: Text('Generando ${report.title.toLowerCase()}...')),
  );
  try {
    final (bytes, ext, mime) = switch (format) {
      _ExportFormat.xlsx => (
        reportToXlsx(report),
        'xlsx',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      ),
      _ExportFormat.pdf => (
        await reportToPdf(report),
        'pdf',
        'application/pdf',
      ),
    };
    if (!kIsWeb) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('La descarga de archivos está disponible en la web.'),
          ),
        );
      return;
    }
    saveQuoteBytes(
      filename: '${report.filename}.$ext',
      bytes: bytes,
      mime: mime,
    );
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('${report.filename}.$ext descargado.')),
      );
  } on Object {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('No se pudo generar el archivo.')),
      );
  }
}
