import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/kilde_icons.dart';
import 'package:nereus_app/features/crm/domain/quote_file.dart';
import 'package:nereus_app/features/crm/domain/report.dart';
import 'package:nereus_app/features/crm/domain/report_pdf.dart';
import 'package:nereus_app/features/crm/domain/report_xlsx.dart';

enum ExportFormat { xlsx, pdf }

/// Menú "Exportar" con Excel y PDF. Exporta lo que se ve: el rango, la
/// búsqueda y los filtros activos.
class ExportButton extends StatelessWidget {
  const ExportButton({
    super.key,
    required this.enabled,
    required this.onExport,
  });

  final bool enabled;
  final Future<void> Function(ExportFormat format) onExport;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icon(Icons.table_chart_outlined, size: 16),
          onPressed: enabled ? () => onExport(ExportFormat.xlsx) : null,
          child: const Text('Excel (.xlsx)'),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
          onPressed: enabled ? () => onExport(ExportFormat.pdf) : null,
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
Future<void> saveReport(
  BuildContext context,
  Report report,
  ExportFormat format,
) async {
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(
    SnackBar(content: Text('Generando ${report.title.toLowerCase()}...')),
  );
  try {
    final (bytes, ext, mime) = switch (format) {
      ExportFormat.xlsx => (
        reportToXlsx(report),
        'xlsx',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      ),
      ExportFormat.pdf => (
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
