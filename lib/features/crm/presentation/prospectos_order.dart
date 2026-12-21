part of 'prospectos_screen.dart';

/// Clave del orden visual de columnas del kanban en las preferencias del usuario.
const prospectosColumnsPrefKey = 'crm.prospectos.columns';

List<LeadColumn> _columnOrder(List<String>? stored) {
  final names = {for (final c in LeadColumn.values) c.name: c};
  return <LeadColumn>{
    for (final name in stored ?? const <String>[])
      if (names.containsKey(name)) names[name]!,
    ...LeadColumn.values,
  }.toList();
}

Future<List<LeadColumn>?> _editOrder(
  BuildContext context,
  List<LeadColumn> current,
) {
  var draft = current.toList();
  return showDialog<List<LeadColumn>>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, update) => AlertDialog(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Ordenar columnas'),
            const SizedBox(height: 6),
            Text(
              'Arrastra desde el ícono de la derecha para cambiar el orden en este navegador.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
        content: SizedBox(
          width: 340,
          height: 336,
          child: ReorderableListView.builder(
            buildDefaultDragHandles: false,
            itemCount: draft.length,
            onReorderItem: (from, to) =>
                update(() => draft.insert(to, draft.removeAt(from))),
            itemBuilder: (context, i) => ListTile(
              key: ValueKey(draft[i]),
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                _columnIcons[draft[i]],
                color: _columnColors[draft[i]],
                size: 20,
              ),
              title: Text(draft[i].label),
              minLeadingWidth: 22,
              trailing: ReorderableDragStartListener(
                index: i,
                child: const SizedBox.square(
                  dimension: 44,
                  child: Icon(Icons.drag_handle),
                ),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => update(() => draft = LeadColumn.values.toList()),
            child: const Text('Restablecer'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, draft),
            child: const Text('Guardar'),
          ),
        ],
      ),
    ),
  );
}

Widget _dragHeader(LeadColumn column, Widget header) {
  final grip = Row(
    children: [
      Expanded(child: header),
      const Icon(Icons.drag_indicator_rounded, size: 18),
    ],
  );
  return MouseRegion(
    cursor: SystemMouseCursors.grab,
    child: Tooltip(
      message: 'Arrastra para mover la columna «${column.label}»',
      child: Draggable<LeadColumn>(
        data: column,
        maxSimultaneousDrags: 1,
        hitTestBehavior: HitTestBehavior.opaque,
        feedback: Material(
          elevation: 5,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _columnIcons[column],
                  color: _columnColors[column],
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(column.label),
              ],
            ),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.4, child: grip),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: grip,
        ),
      ),
    ),
  );
}
