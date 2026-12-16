part of 'prospectos_screen.dart';

/// Vistas de Prospectos (pestañas junto al rango de fechas).
enum _ProspectosView { kanban, list, indicators, calendar, map, directory }

/// Pastillas para cambiar de vista.
class _ViewPills extends StatelessWidget {
  const _ViewPills({
    required this.view,
    required this.onChanged,
    required this.onSearchFiles,
  });

  final VoidCallback onSearchFiles;

  final _ProspectosView view;
  final ValueChanged<_ProspectosView> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Row(
        children: [
          // Desplazable para no ocupar dos filas en móvil.
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (value, label) in const [
                    (_ProspectosView.kanban, 'Kanban'),
                    (_ProspectosView.list, 'Lista'),
                    (_ProspectosView.indicators, 'Indicadores'),
                    (_ProspectosView.calendar, 'Calendario'),
                    (_ProspectosView.map, 'Mapa'),
                    (_ProspectosView.directory, 'Agenda'),
                  ]) ...[
                    FilterPill(
                      label: label,
                      selected: view == value,
                      onTap: () => onChanged(value),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Buscar archivos',
            visualDensity: VisualDensity.compact,
            onPressed: onSearchFiles,
            icon: const Icon(Icons.folder_open_outlined, size: 20),
          ),
        ],
      ),
    );
  }
}
