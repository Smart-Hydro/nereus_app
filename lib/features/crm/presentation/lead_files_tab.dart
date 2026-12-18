import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/widgets/async_body.dart';
import 'package:nereus_app/features/crm/domain/lead_records.dart';
import 'package:nereus_app/features/crm/presentation/lead_file_dialog.dart';
import 'package:nereus_app/features/crm/presentation/lead_file_tile.dart';
import 'package:nereus_app/features/crm/providers/lead_records_providers.dart';

const _parentLabels = {
  'lead': 'Prospecto',
  'requirement': 'Requerimiento',
  'note': 'Nota',
};

/// Todos los archivos del prospecto, también los de requerimientos y notas.
class LeadFilesTab extends ConsumerStatefulWidget {
  const LeadFilesTab({required this.leadId, required this.canWrite, super.key});

  final String leadId;
  final bool canWrite;

  @override
  ConsumerState<LeadFilesTab> createState() => _LeadFilesTabState();
}

class _LeadFilesTabState extends ConsumerState<LeadFilesTab> {
  var _pages = 1;

  @override
  Widget build(BuildContext context) {
    final results = [
      for (var page = 1; page <= _pages; page++)
        ref.watch(
          leadFileSearchProvider((
            q: '',
            tag: '',
            leadId: widget.leadId,
            page: page,
          )),
        ),
    ];
    final items = [
      for (final result in results)
        ...result.value?.items ?? const <LeadFileItem>[],
    ];
    final last = results.last;
    final error = last.hasError && !last.hasValue ? last.error : null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        if (widget.canWrite)
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: () => showLeadFileDialog(
                context,
                parent: (
                  leadId: widget.leadId,
                  requirementId: null,
                  noteId: null,
                ),
              ),
              icon: const Icon(Icons.upload_file, size: 18),
              label: const Text('Subir archivo'),
            ),
          ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          SizedBox(
            height: 240,
            child: AsyncBody(
              isLoading: last.isLoading,
              hasError: error != null,
              isEmpty: true,
              errorMessage: error == null ? '' : userFacingErrorMessage(error),
              isNetworkError: error != null && isNetworkFailure(error),
              emptyMessage: 'Todavía no hay archivos.',
              onRetry: () => ref.invalidate(leadFileSearchProvider),
              child: const SizedBox.shrink(),
            ),
          ),
        for (final file in items)
          LeadFileTile(
            key: ValueKey(file.id),
            file: file,
            contextLabel: _parentLabels[file.parent],
          ),
        if (items.isNotEmpty && error != null)
          TextButton(
            onPressed: () => ref.invalidate(leadFileSearchProvider),
            child: const Text('Reintentar'),
          )
        else if (last.value?.hasMore ?? false)
          TextButton(
            onPressed: () => setState(() => _pages++),
            child: const Text('Cargar más'),
          ),
      ],
    );
  }
}
