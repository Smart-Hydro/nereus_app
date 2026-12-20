import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/lead_import.dart';
import 'package:nereus_app/features/crm/presentation/report_export.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/crm_refresh.dart';

typedef PickedImportFile = ({String name, Uint8List bytes});

/// Se reemplaza en las pruebas.
final leadImportPickerProvider = Provider<Future<PickedImportFile?> Function()>(
  (ref) => () async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['xlsx'],
      withData: true,
    );
    final file = picked?.files.firstOrNull;
    final bytes = file?.bytes;
    if (file == null || bytes == null) return null;
    return (name: file.name, bytes: bytes);
  },
);

/// Asistente: descargar plantilla → subir archivo → revisar → confirmar.
/// Devuelve `true` si se importó algo.
Future<bool?> showLeadImportDialog(BuildContext context) => showDialog<bool>(
  context: context,
  builder: (_) => const _ImportDialog(),
);

class _ImportDialog extends ConsumerStatefulWidget {
  const _ImportDialog();

  @override
  ConsumerState<_ImportDialog> createState() => _ImportDialogState();
}

class _ImportDialogState extends ConsumerState<_ImportDialog> {
  PickedImportFile? _file;
  LeadImportReport? _report;
  bool _busy = false;
  String? _error;

  bool get _done => _report != null && !_report!.dryRun;

  Future<void> _template() async {
    try {
      final bytes = await ref.read(crmRepositoryProvider).leadImportTemplate();
      if (!mounted) return;
      await saveFileBytes(
        context,
        filename: 'plantilla-importar-prospectos.xlsx',
        bytes: Uint8List.fromList(bytes),
        mime:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
    } on Object catch (error) {
      if (mounted) setState(() => _error = userFacingErrorMessage(error));
    }
  }

  Future<void> _pick() async {
    final picked = await ref.read(leadImportPickerProvider)();
    if (picked == null || !mounted) return;
    setState(() {
      _file = picked;
      _report = null;
      _error = null;
    });
    await _send(dryRun: true);
  }

  Future<void> _send({required bool dryRun}) async {
    final file = _file;
    if (file == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final report = await ref
          .read(crmRepositoryProvider)
          .importLeads(name: file.name, bytes: file.bytes, dryRun: dryRun);
      if (!mounted) return;
      setState(() => _report = report);
      if (!dryRun) refreshCrm(ref);
    } on Object catch (error) {
      if (mounted) setState(() => _error = userFacingErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    return AlertDialog(
      title: const Text('Importar prospectos'),
      content: SizedBox(
        width: 560,
        child: _busy && report == null
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (report == null) _Intro(onTemplate: _template),
                    if (report != null) _Summary(report: report, file: _file),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        style: const TextStyle(color: NereusTokens.danger),
                      ),
                    ],
                  ],
                ),
              ),
      ),
      actions: [
        if (_done)
          FilledButton(
            onPressed: () => Navigator.pop(context, report!.valid > 0),
            child: const Text('Cerrar'),
          )
        else ...[
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          if (report == null)
            FilledButton.icon(
              onPressed: _busy ? null : _pick,
              icon: const Icon(Icons.upload_file_rounded, size: 18),
              label: const Text('Elegir archivo'),
            )
          else ...[
            TextButton(
              onPressed: _busy ? null : _pick,
              child: const Text('Cambiar archivo'),
            ),
            FilledButton(
              onPressed: _busy || report.valid == 0
                  ? null
                  : () => _send(dryRun: false),
              child: Text(
                report.valid == 1
                    ? 'Importar 1 prospecto'
                    : 'Importar ${report.valid} prospectos',
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.onTemplate});

  final VoidCallback onTemplate;

  @override
  Widget build(BuildContext context) {
    const steps = [
      'Descarga la plantilla de Excel y llénala, una fila por prospecto.',
      'Solo el nombre es obligatorio, igual que en «Nuevo prospecto».',
      'Súbela aquí: verás qué se creará antes de guardar nada.',
      'Los repetidos (mismo correo, teléfono o nombre y empresa) se omiten.',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 22,
                  child: Text(
                    '${i + 1}.',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Expanded(child: Text(steps[i])),
              ],
            ),
          ),
        const SizedBox(height: 4),
        TextButton.icon(
          onPressed: onTemplate,
          icon: const Icon(Icons.download_rounded, size: 18),
          label: const Text('Descargar plantilla (.xlsx)'),
        ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.report, required this.file});

  final LeadImportReport report;
  final PickedImportFile? file;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    final problems = [
      for (final r in report.rows)
        if (!r.isOk || r.warnings.isNotEmpty) r,
    ];
    final headline = report.dryRun
        ? '${report.total} ${report.total == 1 ? 'fila leída' : 'filas leídas'}'
              '${file == null ? '' : ' en ${file!.name}'}'
        : report.valid == 1
        ? 'Se importó 1 prospecto'
        : 'Se importaron ${report.valid} prospectos';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(headline, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 14),
        Wrap(
          spacing: 28,
          runSpacing: 10,
          children: [
            _Count(
              report.valid,
              report.dryRun ? 'Se crearán' : 'Creados',
              NereusTokens.hydroBlue,
            ),
            _Count(report.duplicates, 'Repetidos (se omiten)', muted),
            _Count(report.errors, 'Con error (se omiten)', NereusTokens.danger),
          ],
        ),
        if (problems.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text(
            'Revisa estas filas',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 220),
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final r in problems)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text.rich(
                      TextSpan(
                        style: const TextStyle(fontSize: 13),
                        children: [
                          TextSpan(
                            text:
                                'Fila ${r.row}'
                                '${r.name.isEmpty ? '' : ' · ${r.name}'}: ',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          TextSpan(
                            text: [
                              if (r.message.isNotEmpty) r.message,
                              ...r.warnings,
                            ].join(' '),
                            style: TextStyle(
                              color: r.isError ? NereusTokens.danger : muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.value, this.label, this.color);

  final int value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '$value',
        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
      Text(label, style: const TextStyle(fontSize: 12)),
    ],
  );
}
