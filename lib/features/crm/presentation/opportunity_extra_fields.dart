import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/features/crm/domain/pipeline_fields.dart';
import 'package:nereus_app/features/crm/providers/sector_providers.dart';

class OpportunityExtraFields extends ConsumerWidget {
  const OpportunityExtraFields({
    required this.points,
    required this.region,
    required this.sectorId,
    required this.onRegion,
    required this.onSector,
    super.key,
  });

  final TextEditingController points;
  final String region;
  final String? sectorId;
  final ValueChanged<String> onRegion;
  final ValueChanged<String?> onSector;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sectors = ref.watch(sectorsProvider).value ?? const <Sector>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        TextField(
          controller: points,
          decoration: const InputDecoration(labelText: 'Cantidad de puntos'),
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: chileRegions.containsKey(region) ? region : '',
          decoration: const InputDecoration(labelText: 'Región'),
          items: [
            const DropdownMenuItem(value: '', child: Text('Sin región')),
            for (final entry in chileRegions.entries)
              DropdownMenuItem(value: entry.key, child: Text(entry.value)),
          ],
          onChanged: (value) => onRegion(value ?? ''),
        ),
        if (sectors.isNotEmpty)
          DropdownButtonFormField<String?>(
            isExpanded: true,
            initialValue: sectors.any((row) => row.id == sectorId)
                ? sectorId
                : null,
            decoration: const InputDecoration(labelText: 'Sector'),
            items: [
              const DropdownMenuItem(child: Text('Sin sector')),
              for (final sector in sectors)
                DropdownMenuItem(value: sector.id, child: Text(sector.name)),
            ],
            onChanged: onSector,
          ),
      ],
    );
  }
}
