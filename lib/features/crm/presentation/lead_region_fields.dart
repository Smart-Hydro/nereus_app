import 'package:flutter/material.dart';
import 'package:nereus_app/features/crm/domain/chile_regions.dart';
import 'package:nereus_app/features/crm/domain/commune_options.dart';
import 'package:nereus_app/features/crm/presentation/commune_field.dart';

/// Región y comuna del prospecto.
class LeadRegionFields extends StatelessWidget {
  const LeadRegionFields({
    required this.region,
    required this.commune,
    required this.onRegion,
    this.inheritedRegion,
    this.regionError,
    this.communeError,
    super.key,
  });

  final String region;
  final TextEditingController commune;
  final ValueChanged<String> onRegion;

  /// Región que aporta la planta o empresa cuando no hay una propia.
  final String? inheritedRegion;
  final String? regionError;
  final String? communeError;

  @override
  Widget build(BuildContext context) {
    final inherited = region.isEmpty ? chileRegion(inheritedRegion) : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          isExpanded: true,
          // This Flutter SDK still reads `value` on DropdownButtonFormField.
          // ignore: deprecated_member_use
          value: chileRegion(region) == null ? '' : region,
          decoration: InputDecoration(
            labelText: 'Región',
            errorText: regionError,
            helperText: inherited == null
                ? null
                : 'En el mapa se usa la de la empresa o planta: '
                      '${inherited.short}.',
          ),
          items: [
            const DropdownMenuItem(value: '', child: Text('Sin región')),
            for (final item in chileRegions)
              DropdownMenuItem(value: item.code, child: Text(item.short)),
          ],
          onChanged: (value) {
            final code = value ?? '';
            // La comuna de otra región ya no corresponde.
            final options = communesOfLeadRegion(code);
            if (matchCommune(options, commune.text) == null) commune.clear();
            onRegion(code);
          },
        ),
        const SizedBox(height: 12),
        CommuneField(
          controller: commune,
          options: communesOfLeadRegion(region),
          errorText: communeError,
        ),
      ],
    );
  }
}
