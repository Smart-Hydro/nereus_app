import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/features/crm/domain/pipeline_fields.dart';
import 'package:nereus_app/features/crm/providers/sector_providers.dart';

class PipelineFilters extends ConsumerWidget {
  const PipelineFilters({
    required this.filter,
    required this.onChanged,
    required this.hiddenStages,
    required this.hiddenDeals,
    required this.showHidden,
    required this.onShowHidden,
    super.key,
  });

  final PipelineFilter filter;
  final ValueChanged<PipelineFilter> onChanged;
  final int hiddenStages;
  final int hiddenDeals;
  final bool showHidden;
  final ValueChanged<bool> onShowHidden;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sectors = ref.watch(sectorsProvider).value ?? const <Sector>[];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      // Una sola fila: en el celular los filtros no le quitan alto al tablero.
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          spacing: 10,
          children: [
            if (hiddenStages > 0)
              FilterChip(
                label: Text('Mostrar ocultas ($hiddenDeals)'),
                selected: showHidden,
                onSelected: onShowHidden,
              ),
            SizedBox(
              width: 140,
              child: TextField(
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Puntos mínimos'),
                onChanged: (value) => onChanged(
                  filter.copyWith(minPoints: int.tryParse(value) ?? 0),
                ),
              ),
            ),
            _Pick<String?>(
              label: 'Región',
              value: filter.region,
              items: const {null: 'Todas las regiones', ...chileRegions},
              onChanged: (value) =>
                  onChanged(filter.copyWith(region: () => value)),
            ),
            if (sectors.isNotEmpty)
              _Pick<String?>(
                label: 'Sector',
                value: filter.sectorId,
                items: {
                  null: 'Todos los sectores',
                  for (final sector in sectors) sector.id: sector.name,
                },
                onChanged: (value) =>
                    onChanged(filter.copyWith(sectorId: () => value)),
              ),
            _Pick<PipelineSort>(
              label: 'Orden',
              value: filter.sort,
              items: const {
                PipelineSort.recent: 'Más recientes',
                PipelineSort.points: 'Más puntos',
                PipelineSort.value: 'Mayor valor',
              },
              onChanged: (value) => onChanged(filter.copyWith(sort: value)),
            ),
          ],
        ),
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
    return SizedBox(
      width: 210,
      child: DropdownButtonFormField<T>(
        isExpanded: true,
        initialValue: value,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final entry in items.entries)
            DropdownMenuItem<T>(value: entry.key, child: Text(entry.value)),
        ],
        onChanged: (next) => onChanged(next as T),
      ),
    );
  }
}
