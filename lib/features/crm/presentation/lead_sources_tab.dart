import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/widgets/async_body.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/presentation/lead_source_editor.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/crm_refresh.dart';

/// Pestaña "Orígenes" de Catálogos. Desactivar un origen lo oculta del formulario
/// de prospectos sin borrarlo; el listado muestra también los inactivos.
class LeadSourcesTab extends ConsumerWidget {
  const LeadSourcesTab({super.key, required this.canManage});

  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(leadSourcesProvider);
    final rows = snap.value ?? const <LeadSourceItem>[];
    return Column(
      children: [
        if (canManage)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: () => _create(context),
                icon: const Icon(Icons.add),
                label: const Text('Nuevo origen'),
              ),
            ),
          ),
        Expanded(
          child: AsyncBody(
            isLoading: snap.isLoading,
            hasError: snap.hasError,
            isEmpty: rows.isEmpty,
            emptyMessage: 'Todavía no hay orígenes.',
            errorMessage: snap.hasError
                ? userFacingErrorMessage(snap.error!)
                : 'No pudimos cargar esta vista.',
            isNetworkError: isNetworkFailure(snap.error ?? 'Error'),
            onRetry: () => ref.invalidate(leadSourcesProvider),
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              itemCount: rows.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (context, i) => _SourceRow(
                source: rows[i],
                canManage: canManage,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _create(BuildContext context) async {
    await showLeadSourceEditor(context);
  }
}

class _SourceRow extends ConsumerWidget {
  const _SourceRow({required this.source, required this.canManage});

  final LeadSourceItem source;
  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final color = colorFromHex(source.color);
    return Card(
      child: ListTile(
        leading: CircleAvatar(radius: 8, backgroundColor: color),
        title: Text(source.name),
        subtitle: Text(source.isActive ? 'Activo' : 'Inactivo'),
        trailing: canManage
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Editar origen',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => showLeadSourceEditor(
                      context,
                      initial: source,
                    ),
                  ),
                  Switch(
                    value: source.isActive,
                    onChanged: (value) => _toggle(context, ref, value),
                  ),
                ],
              )
            : null,
      ),
    );
  }

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    bool active,
  ) async {
    try {
      await ref
          .read(crmRepositoryProvider)
          .updateLeadSource(id: source.id, isActive: active);
      refreshCrm(ref);
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }
}
