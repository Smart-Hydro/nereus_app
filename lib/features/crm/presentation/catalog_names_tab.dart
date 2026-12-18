import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/widgets/async_body.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/crm/presentation/name_dialog.dart';

/// Elemento de un catálogo que solo tiene nombre.
typedef NamedEntry = ({String id, String name});

/// Pestaña genérica de Catálogos para listas de nombres (sectores, canales).
/// Solo el Líder o un admin crea, renombra y quita; el resto solo mira.
class CatalogNamesTab extends StatelessWidget {
  const CatalogNamesTab({
    super.key,
    required this.noun,
    required this.snap,
    required this.onRetry,
    required this.canManage,
    required this.onCreate,
    required this.onRename,
    required this.onDelete,
    this.emptyMessage,
  });

  /// En singular y minúscula: "sector", "canal".
  final String noun;
  final AsyncValue<List<NamedEntry>> snap;
  final VoidCallback onRetry;
  final bool canManage;
  final Future<void> Function(String name) onCreate;
  final Future<void> Function(String id, String name) onRename;
  final Future<void> Function(String id) onDelete;
  final String? emptyMessage;

  Future<void> _run(BuildContext context, Future<void> Function() job) async {
    try {
      await job();
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = snap.value ?? const <NamedEntry>[];
    return Column(
      children: [
        if (canManage)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: () async {
                  final name = await showNameDialog(
                    context,
                    title: 'Nuevo $noun',
                    label: 'Nombre',
                    confirm: 'Agregar',
                  );
                  if (name == null || name.length < 2 || !context.mounted) {
                    return;
                  }
                  await _run(context, () => onCreate(name));
                },
                icon: const Icon(Icons.add),
                label: Text('Nuevo $noun'),
              ),
            ),
          ),
        Expanded(
          child: AsyncBody(
            isLoading: snap.isLoading,
            hasError: snap.hasError,
            isEmpty: rows.isEmpty,
            emptyMessage: emptyMessage ?? 'Todavía no hay ${noun}s.',
            errorMessage: snap.hasError
                ? userFacingErrorMessage(snap.error!)
                : 'No pudimos cargar esta vista.',
            isNetworkError: isNetworkFailure(snap.error ?? 'Error'),
            onRetry: onRetry,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              itemCount: rows.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final row = rows[i];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(row.name),
                  trailing: !canManage
                      ? null
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Renombrar',
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              onPressed: () async {
                                final name = await showNameDialog(
                                  context,
                                  title: 'Renombrar $noun',
                                  label: 'Nombre',
                                  initial: row.name,
                                );
                                if (name == null ||
                                    name.length < 2 ||
                                    name == row.name ||
                                    !context.mounted) {
                                  return;
                                }
                                await _run(
                                  context,
                                  () => onRename(row.id, name),
                                );
                              },
                            ),
                            IconButton(
                              tooltip: 'Quitar',
                              icon: const Icon(Icons.delete_outline, size: 18),
                              onPressed: () async {
                                final ok = await confirmAction(
                                  context,
                                  title: 'Quitar $noun',
                                  message:
                                      '"${row.name}" dejará de ofrecerse. Lo ya registrado conserva su nombre.',
                                  confirmLabel: 'Quitar',
                                );
                                if (!ok || !context.mounted) return;
                                await _run(context, () => onDelete(row.id));
                              },
                            ),
                          ],
                        ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
