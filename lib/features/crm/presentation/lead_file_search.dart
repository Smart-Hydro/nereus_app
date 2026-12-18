import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/widgets/async_body.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/crm/domain/lead_records.dart';
import 'package:nereus_app/features/crm/presentation/lead_file_tile.dart';
import 'package:nereus_app/features/crm/providers/lead_records_providers.dart';

/// Buscador de archivos de todos los prospectos, por texto y etiqueta.
Future<void> showLeadFileSearch(
  BuildContext context, {
  required ValueChanged<String> onOpenLead,
}) {
  return showEntitySheet<void>(
    context: context,
    title: 'Buscar archivos',
    maxWidth: 640,
    child: _FileSearch(onOpenLead: onOpenLead),
  );
}

class _FileSearch extends ConsumerStatefulWidget {
  const _FileSearch({required this.onOpenLead});

  final ValueChanged<String> onOpenLead;

  @override
  ConsumerState<_FileSearch> createState() => _FileSearchState();
}

class _FileSearchState extends ConsumerState<_FileSearch> {
  Timer? _debounce;
  var _q = '';
  var _tag = '';
  var _pages = 1;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onText(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        setState(() {
          _q = value.trim();
          _pages = 1;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tags = ref.watch(leadFileTagsProvider).value ?? const [];
    final results = [
      for (var page = 1; page <= _pages; page++)
        ref.watch(
          leadFileSearchProvider((q: _q, tag: _tag, leadId: null, page: page)),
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
        TextField(
          autofocus: true,
          onChanged: _onText,
          decoration: const InputDecoration(
            labelText: 'Nombre, etiqueta, prospecto o empresa',
            prefixIcon: Icon(Icons.search, size: 18),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final entry in tags)
              FilterChip(
                label: Text('${entry.tag} (${entry.count})'),
                selected: _tag == entry.tag,
                onSelected: (selected) => setState(() {
                  _tag = selected ? entry.tag : '';
                  _pages = 1;
                }),
              ),
          ],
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
              emptyMessage: 'No encontramos archivos.',
              onRetry: () => ref.invalidate(leadFileSearchProvider),
              child: const SizedBox.shrink(),
            ),
          ),
        for (final file in items)
          LeadFileTile(
            key: ValueKey(file.id),
            file: file,
            contextLabel: file.leadName,
            onOpenLead: () {
              Navigator.of(context).pop();
              widget.onOpenLead(file.leadId);
            },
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
