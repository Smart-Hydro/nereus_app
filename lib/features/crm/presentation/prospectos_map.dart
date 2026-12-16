import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/async_body.dart';
import 'package:nereus_app/features/crm/domain/chile_regions.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_records.dart';
import 'package:nereus_app/features/crm/presentation/indicator_group_panel.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/lead_records_providers.dart';

/// Mismas teselas que el mapa de equipos. Se reemplaza en las pruebas.
final leadMapTilesProvider = Provider<Widget>(
  (ref) => TileLayer(
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    userAgentPackageName: 'app.smarthydro.nereus_app',
  ),
);

/// Vista Mapa de Prospectos: círculos por región y ranking.
class ProspectosMapView extends ConsumerWidget {
  const ProspectosMapView({
    required this.range,
    required this.leads,
    required this.onOpenLead,
    super.key,
  });

  final LeadCreatedRange range;

  /// Prospectos del rango, para el panel de cada región.
  final List<LeadItem> leads;
  final ValueChanged<String> onOpenLead;

  void _openRegion(BuildContext context, RegionSummary row) {
    showIndicatorGroupPanel(
      context,
      title: row.name,
      leads: [
        for (final lead in leads)
          if (lead.regionEffective == row.code) lead,
      ],
      onOpenLead: onOpenLead,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(leadRegionsProvider(range));
    final rows = data.value;
    if (rows == null) {
      return AsyncBody(
        isLoading: data.isLoading,
        hasError: data.hasError,
        isEmpty: true,
        errorMessage: data.error == null
            ? ''
            : userFacingErrorMessage(data.error!),
        isNetworkError: data.error != null && isNetworkFailure(data.error!),
        onRetry: () => ref.invalidate(leadRegionsProvider(range)),
        child: const SizedBox.shrink(),
      );
    }
    final ranking = [
      for (final row in rows)
        if (row.code != null && row.prospects > 0) row,
    ]..sort((a, b) => b.prospects.compareTo(a.prospects));
    final unplaced = rows.where((r) => r.code == null).firstOrNull;
    final top = ranking.isEmpty ? 1 : ranking.first.prospects;
    final map = ClipRRect(
      borderRadius: BorderRadius.circular(NereusTokens.radiusMd),
      child: FlutterMap(
        options: MapOptions(
          initialCameraFit: CameraFit.bounds(
            bounds: LatLngBounds(
              const LatLng(-18, -74),
              const LatLng(-53, -69),
            ),
            padding: const EdgeInsets.all(16),
          ),
        ),
        children: [
          ref.watch(leadMapTilesProvider),
          MarkerLayer(
            markers: [
              for (final row in ranking)
                if (chileRegion(row.code) case final region?)
                  _marker(context, row, region, top),
            ],
          ),
          const Align(
            alignment: Alignment.bottomRight,
            child: ColoredBox(
              color: Colors.white70,
              child: Text(
                ' © OpenStreetMap ',
                style: TextStyle(fontSize: 10, color: Colors.black87),
              ),
            ),
          ),
        ],
      ),
    );
    final side = _Ranking(
      ranking: ranking,
      unplaced: unplaced,
      onOpen: (row) => _openRegion(context, row),
    );
    if (MediaQuery.sizeOf(context).width >= 960) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: map),
            const SizedBox(width: 16),
            SizedBox(width: 340, child: SingleChildScrollView(child: side)),
          ],
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        SizedBox(height: 380, child: map),
        const SizedBox(height: 12),
        side,
      ],
    );
  }

  Marker _marker(
    BuildContext context,
    RegionSummary row,
    ChileRegion region,
    int top,
  ) {
    // El área del círculo crece con la cantidad.
    final size = 28 + 32 * math.sqrt(row.prospects / top);
    return Marker(
      point: LatLng(region.lat, region.lng),
      width: size,
      height: size,
      child: Semantics(
        button: true,
        label: '${row.name}: ${row.prospects} prospectos',
        child: Tooltip(
          message: '${row.name}: ${row.prospects}',
          child: GestureDetector(
            key: ValueKey('region-${row.code}'),
            onTap: () => _openRegion(context, row),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: NereusTokens.hydroBlue.withValues(alpha: 0.85),
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Center(
                child: Text(
                  '${row.prospects}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Ranking extends StatelessWidget {
  const _Ranking({
    required this.ranking,
    required this.unplaced,
    required this.onOpen,
  });

  final List<RegionSummary> ranking;
  final RegionSummary? unplaced;
  final ValueChanged<RegionSummary> onOpen;

  @override
  Widget build(BuildContext context) {
    final missing = unplaced;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (missing != null && missing.prospects > 0)
          Card(
            child: ListTile(
              leading: const Icon(Icons.wrong_location_outlined),
              title: Text(
                missing.prospects == 1
                    ? '1 prospecto sin región'
                    : '${missing.prospects} prospectos sin región',
              ),
              subtitle: const Text(
                'No aparecen en el mapa. Edítalos para asignar su región.',
              ),
              onTap: () => onOpen(missing),
            ),
          ),
        Text(
          'Ranking de regiones',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        if (ranking.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('No hay prospectos con región en este rango.'),
          ),
        for (final (index, row) in ranking.indexed)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: Text('${index + 1}'),
            title: Text(chileRegion(row.code)?.short ?? row.name),
            subtitle: Text(
              '${row.withRequirement} con requerimiento · '
              '${row.withOpportunity} con oportunidad · ${row.won} ganados',
            ),
            trailing: Text(
              '${row.prospects}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            onTap: () => onOpen(row),
          ),
      ],
    );
  }
}
