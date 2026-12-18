import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/theme/breakpoints.dart';
import 'package:nereus_app/core/theme/kilde_icons.dart';
import 'package:nereus_app/features/crm/domain/pipeline_fields.dart';
import 'package:nereus_app/features/crm/providers/sector_providers.dart';

/// Opciones del Pipeline que no son del modelo de filtro: solo en curso y
/// mostrar las etapas ocultas.
typedef PipelineToggles = ({bool hideClosed, bool showHidden});

int pipelineFilterCount(PipelineFilter f, PipelineToggles t) =>
    (f.minPoints > 0 ? 1 : 0) +
    (f.region != null ? 1 : 0) +
    (f.sectorId != null ? 1 : 0) +
    (f.sort != PipelineSort.recent ? 1 : 0) +
    (t.hideClosed ? 1 : 0) +
    (t.showHidden ? 1 : 0);

/// Botón "Filtros" con contador. Abre un panel (hoja en móvil, diálogo en
/// escritorio) con región, sector, puntos, orden y las opciones del tablero.
class PipelineFilterButton extends ConsumerWidget {
  const PipelineFilterButton({
    super.key,
    required this.filter,
    required this.toggles,
    required this.hiddenStages,
    required this.hiddenDeals,
    required this.onChanged,
    required this.onToggles,
  });

  final PipelineFilter filter;
  final PipelineToggles toggles;
  final int hiddenStages;
  final int hiddenDeals;
  final ValueChanged<PipelineFilter> onChanged;
  final ValueChanged<PipelineToggles> onToggles;

  Future<void> _open(BuildContext context) {
    Widget panel(BuildContext _) => _Panel(
      filter: filter,
      toggles: toggles,
      hiddenStages: hiddenStages,
      hiddenDeals: hiddenDeals,
      onChanged: onChanged,
      onToggles: onToggles,
    );
    if (context.isCompact) {
      return showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: panel,
      );
    }
    return showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        alignment: Alignment.topRight,
        insetPadding: const EdgeInsets.fromLTRB(16, 150, 24, 16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: panel(c),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = pipelineFilterCount(filter, toggles);
    return OutlinedButton.icon(
      onPressed: () => _open(context),
      icon: const Icon(KildeIcons.filter, size: 16),
      style: const ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(0, 40)),
      ),
      label: Text(count == 0 ? 'Filtros' : 'Filtros · $count'),
    );
  }
}

class _Panel extends ConsumerStatefulWidget {
  const _Panel({
    required this.filter,
    required this.toggles,
    required this.hiddenStages,
    required this.hiddenDeals,
    required this.onChanged,
    required this.onToggles,
  });

  final PipelineFilter filter;
  final PipelineToggles toggles;
  final int hiddenStages;
  final int hiddenDeals;
  final ValueChanged<PipelineFilter> onChanged;
  final ValueChanged<PipelineToggles> onToggles;

  @override
  ConsumerState<_Panel> createState() => _PanelState();
}

class _PanelState extends ConsumerState<_Panel> {
  late var _filter = widget.filter;
  late var _toggles = widget.toggles;
  late final _points = TextEditingController(
    text: widget.filter.minPoints > 0 ? '${widget.filter.minPoints}' : '',
  );

  @override
  void dispose() {
    _points.dispose();
    super.dispose();
  }

  void _set(PipelineFilter next) {
    setState(() => _filter = next);
    widget.onChanged(next);
  }

  void _setToggles(PipelineToggles next) {
    setState(() => _toggles = next);
    widget.onToggles(next);
  }

  @override
  Widget build(BuildContext context) {
    final sectors = ref.watch(sectorsProvider).value ?? const <Sector>[];
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Filtros',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      _points.clear();
                      _set(const PipelineFilter());
                      _setToggles((hideClosed: false, showHidden: false));
                    },
                    child: const Text('Limpiar'),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Solo en curso'),
                subtitle: const Text('Oculta las ganadas y perdidas'),
                value: _toggles.hideClosed,
                onChanged: (v) => _setToggles((
                  hideClosed: v,
                  showHidden: _toggles.showHidden,
                )),
              ),
              if (widget.hiddenStages > 0)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Mostrar ocultas (${widget.hiddenDeals})'),
                  subtitle: const Text('Etapas que la sucursal ocultó'),
                  value: _toggles.showHidden,
                  onChanged: (v) => _setToggles(
                    (hideClosed: _toggles.hideClosed, showHidden: v),
                  ),
                ),
              const SizedBox(height: 8),
              _Pick<String?>(
                label: 'Región',
                value: _filter.region,
                items: const {null: 'Todas las regiones', ...chileRegions},
                onChanged: (v) => _set(_filter.copyWith(region: () => v)),
              ),
              if (sectors.isNotEmpty) ...[
                const SizedBox(height: 12),
                _Pick<String?>(
                  label: 'Sector',
                  value: _filter.sectorId,
                  items: {
                    null: 'Todos los sectores',
                    for (final s in sectors) s.id: s.name,
                  },
                  onChanged: (v) => _set(_filter.copyWith(sectorId: () => v)),
                ),
              ],
              const SizedBox(height: 12),
              _Pick<PipelineSort>(
                label: 'Orden',
                value: _filter.sort,
                items: const {
                  PipelineSort.recent: 'Más recientes',
                  PipelineSort.points: 'Más puntos',
                  PipelineSort.value: 'Mayor valor',
                },
                onChanged: (v) => _set(_filter.copyWith(sort: v)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _points,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Puntos mínimos'),
                onChanged: (v) =>
                    _set(_filter.copyWith(minPoints: int.tryParse(v) ?? 0)),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

/// Chips de los filtros activos, cada uno con su ✕.
class PipelineActiveFilters extends ConsumerWidget {
  const PipelineActiveFilters({
    super.key,
    required this.filter,
    required this.toggles,
    required this.onChanged,
    required this.onToggles,
  });

  final PipelineFilter filter;
  final PipelineToggles toggles;
  final ValueChanged<PipelineFilter> onChanged;
  final ValueChanged<PipelineToggles> onToggles;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (pipelineFilterCount(filter, toggles) == 0) {
      return const SizedBox.shrink();
    }
    final sectors = ref.watch(sectorsProvider).value ?? const <Sector>[];
    Widget chip(String label, VoidCallback remove) => InputChip(
      label: Text(label),
      onDeleted: remove,
      deleteIcon: const Icon(KildeIcons.clear, size: 14),
      visualDensity: VisualDensity.compact,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          if (toggles.hideClosed)
            chip(
              'Solo en curso',
              () => onToggles((
                hideClosed: false,
                showHidden: toggles.showHidden,
              )),
            ),
          if (toggles.showHidden)
            chip(
              'Con etapas ocultas',
              () => onToggles((
                hideClosed: toggles.hideClosed,
                showHidden: false,
              )),
            ),
          if (filter.region != null)
            chip(
              'Región: ${chileRegions[filter.region] ?? filter.region}',
              () => onChanged(filter.copyWith(region: () => null)),
            ),
          if (filter.sectorId != null)
            chip(
              'Sector: ${sectors.where((s) => s.id == filter.sectorId).map((s) => s.name).firstOrNull ?? 'Otro'}',
              () => onChanged(filter.copyWith(sectorId: () => null)),
            ),
          if (filter.minPoints > 0)
            chip(
              'Desde ${filter.minPoints} puntos',
              () => onChanged(filter.copyWith(minPoints: 0)),
            ),
          if (filter.sort != PipelineSort.recent)
            chip(
              filter.sort == PipelineSort.points
                  ? 'Orden: más puntos'
                  : 'Orden: mayor valor',
              () => onChanged(filter.copyWith(sort: PipelineSort.recent)),
            ),
        ],
      ),
    );
  }
}

class _Pick<T> extends StatelessWidget {
  const _Pick({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final T value;
  final Map<T, String> items;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      isExpanded: true,
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final entry in items.entries)
          DropdownMenuItem<T>(value: entry.key, child: Text(entry.value)),
      ],
      onChanged: (next) => onChanged(next as T),
    );
  }
}
