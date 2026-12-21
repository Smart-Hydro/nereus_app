part of 'prospectos_screen.dart';

/// Vistas de Prospectos (pestañas junto al rango de fechas).
enum _ProspectosView { kanban, list, indicators, calendar, map, directory }

extension _ProspectosViewUrl on _ProspectosView {
  String get label => switch (this) {
    _ProspectosView.kanban => 'Kanban',
    _ProspectosView.list => 'Lista',
    _ProspectosView.indicators => 'Indicadores',
    _ProspectosView.calendar => 'Calendario',
    _ProspectosView.map => 'Mapa',
    _ProspectosView.directory => 'Agenda',
  };

  /// Valor del parámetro `vista` de la URL.
  String get slug => switch (this) {
    _ProspectosView.kanban => 'kanban',
    _ProspectosView.list => 'lista',
    _ProspectosView.indicators => 'indicadores',
    _ProspectosView.calendar => 'calendario',
    _ProspectosView.map => 'mapa',
    _ProspectosView.directory => 'agenda',
  };

  static _ProspectosView parse(String? slug) => _ProspectosView.values
      .firstWhere((v) => v.slug == slug, orElse: () => _ProspectosView.kanban);
}

/// Pestañas de vista, en el orden de siempre.
class _ViewTabs extends StatelessWidget {
  const _ViewTabs({
    super.key,
    required this.view,
    required this.onChanged,
    required this.onSearchFiles,
    this.filesKey,
  });

  final Key? filesKey;

  final VoidCallback onSearchFiles;
  final _ProspectosView view;
  final ValueChanged<_ProspectosView> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: WaterTabs<_ProspectosView>(
              selected: view,
              onChanged: onChanged,
              items: const [
                WaterTabItem(
                  value: _ProspectosView.kanban,
                  label: 'Kanban',
                  icon: KildeIcons.kanban,
                ),
                WaterTabItem(
                  value: _ProspectosView.list,
                  label: 'Lista',
                  icon: KildeIcons.list,
                ),
                WaterTabItem(
                  value: _ProspectosView.indicators,
                  label: 'Indicadores',
                  icon: KildeIcons.indicators,
                ),
                WaterTabItem(
                  value: _ProspectosView.calendar,
                  label: 'Calendario',
                  icon: KildeIcons.calendar,
                ),
                WaterTabItem(
                  value: _ProspectosView.map,
                  label: 'Mapa',
                  icon: KildeIcons.map,
                ),
                WaterTabItem(
                  value: _ProspectosView.directory,
                  label: 'Agenda',
                  icon: KildeIcons.agenda,
                ),
              ],
            ),
          ),
          IconButton(
            key: filesKey,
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
