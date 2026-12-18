import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/crm/domain/lead_records.dart';
import 'package:nereus_app/features/crm/domain/quote_file.dart';
import 'package:nereus_app/features/crm/presentation/lead_file_dialog.dart';
import 'package:nereus_app/features/crm/presentation/lead_record_action.dart';
import 'package:nereus_app/features/crm/providers/lead_records_providers.dart';

/// Fila de un archivo: descargar, editar y borrar.
class LeadFileTile extends ConsumerWidget {
  const LeadFileTile({
    required this.file,
    this.contextLabel,
    this.onOpenLead,
    super.key,
  });

  final LeadFileItem file;

  /// Prospecto u origen, para listados que mezclan varios.
  final String? contextLabel;
  final VoidCallback? onOpenLead;

  /// Descarga con el cliente autenticado; el archivo no tiene URL pública.
  Future<void> _download(BuildContext context, WidgetRef ref) async {
    try {
      final bytes = await ref
          .read(leadRecordsRepositoryProvider)
          .download(file);
      final filename = file.originalFilename.isEmpty
          ? file.name
          : file.originalFilename;
      if (kIsWeb) {
        saveQuoteBytes(
          filename: filename,
          bytes: bytes,
          mime: file.contentType.isEmpty
              ? 'application/octet-stream'
              : file.contentType,
        );
      } else {
        await FilePicker.platform.saveFile(
          fileName: filename,
          bytes: Uint8List.fromList(bytes),
        );
      }
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await confirmAction(
      context,
      title: 'Borrar archivo',
      message: '¿Borrar "${file.name}"?',
      confirmLabel: 'Borrar',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await runLeadRecordAction(
      context,
      ref,
      () => ref.read(leadRecordsRepositoryProvider).deleteFile(file),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final small = Theme.of(context).textTheme.bodySmall;
    final manage = canManageLeadRecord(ref, file.uploadedById);
    final meta = [
      if (contextLabel != null) contextLabel!,
      leadFileSize(file.sizeBytes),
      if (file.created != null) NereusFormat.dateTime(file.created),
      if (file.uploadedByName.isNotEmpty) file.uploadedByName,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (file.description.isNotEmpty) Text(file.description),
                Text(meta, style: small),
                if (file.tags.isNotEmpty)
                  Text(file.tags.map((t) => '#$t').join(' '), style: small),
                if (onOpenLead != null)
                  TextButton(
                    onPressed: onOpenLead,
                    child: const Text('Abrir ficha'),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Descargar',
            icon: const Icon(Icons.file_download_outlined, size: 20),
            onPressed: () => _download(context, ref),
          ),
          if (manage)
            PopupMenuButton<String>(
              tooltip: 'Más acciones del archivo',
              onSelected: (action) => action == 'edit'
                  ? showLeadFileDialog(context, file: file)
                  : _delete(context, ref),
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'edit', child: Text('Editar')),
                PopupMenuItem(value: 'delete', child: Text('Borrar')),
              ],
            ),
        ],
      ),
    );
  }
}

/// Archivos de un prospecto, requerimiento o nota, con su botón para subir.
class LeadFilesSection extends ConsumerWidget {
  const LeadFilesSection({
    required this.parent,
    required this.canWrite,
    this.action,
    super.key,
  });

  final LeadFileParent parent;
  final bool canWrite;

  /// Acción propia del dueño, en la misma fila que "Adjuntar".
  final Widget? action;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final files = ref.watch(leadFilesProvider(parent));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final file in files.value ?? const <LeadFileItem>[])
          LeadFileTile(file: file),
        if (files.hasError && !files.hasValue)
          Row(
            children: [
              const Expanded(child: Text('No pudimos cargar los archivos.')),
              TextButton(
                onPressed: () => ref.invalidate(leadFilesProvider(parent)),
                child: const Text('Reintentar'),
              ),
            ],
          ),
        if (canWrite)
          Wrap(
            children: [
              if (action != null) action!,
              TextButton.icon(
                onPressed: () => showLeadFileDialog(context, parent: parent),
                icon: const Icon(Icons.attach_file, size: 16),
                label: const Text('Adjuntar'),
              ),
            ],
          ),
      ],
    );
  }
}
