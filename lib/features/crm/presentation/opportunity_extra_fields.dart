import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/domain/commune_options.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/domain/pipeline_fields.dart';
import 'package:nereus_app/features/crm/presentation/commune_field.dart';
import 'package:nereus_app/features/crm/presentation/name_dialog.dart';
import 'package:nereus_app/features/crm/providers/sector_providers.dart';

const _newSector = '__nuevo_sector__';

class OpportunityExtraFields extends ConsumerWidget {
  const OpportunityExtraFields({
    required this.points,
    required this.region,
    required this.commune,
    required this.sectorId,
    required this.onRegion,
    required this.onSector,
    super.key,
  });

  final TextEditingController points;
  final String region;
  final TextEditingController commune;
  final String? sectorId;
  final ValueChanged<String> onRegion;
  final ValueChanged<String?> onSector;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sectors = ref.watch(sectorsProvider).value ?? const <Sector>[];
    final role = ref.watch(sessionProvider).value?.currentBranch?.roleCode;
    final canCreate = role == null || kildeSeesTeam(role);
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
          onChanged: (value) {
            final code = value ?? '';
            // La comuna de otra región ya no corresponde.
            final options = communesOfPipelineRegion(code);
            if (matchCommune(options, commune.text) == null) commune.clear();
            onRegion(code);
          },
        ),
        CommuneField(
          controller: commune,
          options: communesOfPipelineRegion(region),
        ),
        DropdownButtonFormField<String?>(
          key: ValueKey('sector-$sectorId-${sectors.length}'),
          isExpanded: true,
          initialValue: sectors.any((row) => row.id == sectorId)
              ? sectorId
              : null,
          decoration: const InputDecoration(labelText: 'Sector'),
          items: [
            const DropdownMenuItem(child: Text('Sin sector')),
            for (final sector in sectors)
              DropdownMenuItem(value: sector.id, child: Text(sector.name)),
            if (canCreate)
              const DropdownMenuItem(
                value: _newSector,
                child: Text('+ Nuevo sector'),
              ),
          ],
          onChanged: (value) async {
            if (value != _newSector) {
              onSector(value);
              return;
            }
            final name = await showNameDialog(
              context,
              title: 'Nuevo sector',
              label: 'Nombre del sector',
              confirm: 'Agregar',
            );
            if (name == null || name.length < 2 || !context.mounted) return;
            try {
              final created = await SectorActions(ref).create(name);
              onSector(created.id);
            } on Object catch (error) {
              if (context.mounted) showFriendlyError(context, error);
            }
          },
        ),
      ],
    );
  }
}
