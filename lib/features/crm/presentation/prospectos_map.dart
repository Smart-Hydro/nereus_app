import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/motion.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/async_body.dart';
import 'package:nereus_app/core/widgets/chart_motion.dart';
import 'package:nereus_app/features/crm/domain/chile_regions.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_records.dart';
import 'package:nereus_app/features/crm/presentation/indicator_group_panel.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/lead_records_providers.dart';

/// Teselas de OpenStreetMap, las mismas del mapa de equipos. Se reemplaza en
/// las pruebas.
///
/// Es una fábrica y no un widget guardado: `TileLayer` cierra su cliente HTTP
/// al desmontarse, así que reutilizar la misma instancia al volver a la vista
/// dejaba el mapa sin teselas (gris). CARTO se descartó: ahora exige API key.
final leadMapTilesProvider = Provider<Widget Function()>(
  (ref) =>
      () => TileLayer(
        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        userAgentPackageName: 'app.smarthydro.nereus_app',
      ),
);

/// Color por volumen: de turquesa (poco) a azul marino (mucho).
Color _heat(double t) => t < 0.5
    ? Color.lerp(NereusTokens.mint, NereusTokens.hydroBlue, t * 2)!
    : Color.lerp(NereusTokens.hydroBlue, NereusTokens.navy, (t - 0.5) * 2)!;

/// Vista Mapa de Prospectos: mapa de calor por región, ranking y detalle.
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
    return RegionMap(
      rows: rows,
      noun: 'prospectos',
      nounOne: 'prospecto',
      openLabel: 'Ver prospectos',
      emptyText: 'No hay prospectos con región en este rango.',
      detail: (row) =>
          '${row.prospects} prospectos · ${row.withRequirement} con '
          'requerimiento · ${row.withOpportunity} con oportunidad · '
          '${row.won} ganados',
      rowDetail: (row) =>
          '${row.withRequirement} con requerimiento · '
          '${row.withOpportunity} con oportunidad · ${row.won} ganados',
      onOpen: (row) => showIndicatorGroupPanel(
        context,
        title: row.name,
        leads: [
          for (final lead in leads)
            if (lead.regionEffective == row.code) lead,
        ],
        onOpenLead: onOpenLead,
      ),
    );
  }
}

/// Mapa de calor por región, genérico: lo usan Prospectos y el Pipeline.
/// Cada fila trae su cantidad en `prospects`; los textos los pone quien lo usa.
class RegionMap extends ConsumerStatefulWidget {
  const RegionMap({
    required this.rows,
    required this.noun,
    required this.nounOne,
    required this.openLabel,
    required this.emptyText,
    required this.detail,
    required this.rowDetail,
    required this.onOpen,
    super.key,
  });

  final List<RegionSummary> rows;

  /// "prospectos" / "oportunidades" y su singular.
  final String noun;
  final String nounOne;
  final String openLabel;
  final String emptyText;
  final String Function(RegionSummary row) detail;
  final String Function(RegionSummary row) rowDetail;
  final ValueChanged<RegionSummary> onOpen;

  @override
  ConsumerState<RegionMap> createState() => _RegionMapState();
}

class _RegionMapState extends ConsumerState<RegionMap> {
  final _controller = MapController();

  /// Una capa por montaje: su cliente HTTP se cierra al desmontarla.
  late final Widget _tiles = ref.read(leadMapTilesProvider)();
  String? _selected;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _select(RegionSummary row, {bool fly = false}) {
    setState(() => _selected = row.code);
    final region = chileRegion(row.code);
    if (fly && region != null) {
      try {
        _controller.move(LatLng(region.lat, region.lng), 7);
      } on Object {
        // El mapa aún no está montado (p. ej. en pruebas): no pasa nada.
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows;
    final ranking = [
      for (final row in rows)
        if (row.code != null && row.prospects > 0) row,
    ]..sort((a, b) => b.prospects.compareTo(a.prospects));
    final unplaced = rows.where((r) => r.code == null).firstOrNull;
    final top = ranking.isEmpty ? 1 : ranking.first.prospects;
    final selected = ranking.where((r) => r.code == _selected).firstOrNull;
    final points = [
      for (final row in ranking)
        if (chileRegion(row.code) case final r?) LatLng(r.lat, r.lng),
    ];
    final map = ClipRRect(
      borderRadius: BorderRadius.circular(NereusTokens.radiusMd),
      child: LayoutBuilder(
        builder: (context, box) {
          // Cámara calculada aquí: `CameraFit` al montar dejaba las teselas
          // abortadas y el mapa gris.
          final (center, zoom) = _camera(points, box.biggest);
          return FlutterMap(
            mapController: _controller,
            options: MapOptions(
              initialCenter: center,
              initialZoom: zoom,
              minZoom: 3,
              maxZoom: 10,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
            ),
            children: [
              _tiles,
              MarkerLayer(
                // Los más chicos se dibujan encima para no taparlos.
                markers: [
                  for (final row in ranking.reversed)
                    if (chileRegion(row.code) case final region?)
                      _marker(row, region, top, isTop: row == ranking.first),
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
              Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: _Legend(noun: widget.noun),
                ),
              ),
            ],
          );
        },
      ),
    );
    final side = _Side(
      noun: widget.noun,
      nounOne: widget.nounOne,
      openLabel: widget.openLabel,
      emptyText: widget.emptyText,
      detail: widget.detail,
      rowDetail: widget.rowDetail,
      ranking: ranking,
      unplaced: unplaced,
      selected: selected,
      onSelect: (row) => _select(row, fly: true),
      onOpen: widget.onOpen,
    );
    final stats = _StatsStrip(
      noun: widget.noun,
      ranking: ranking,
      unplaced: unplaced,
    );
    if (MediaQuery.sizeOf(context).width >= 960) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          children: [
            stats,
            const SizedBox(height: 12),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: map),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 340,
                    child: SingleChildScrollView(child: side),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        stats,
        const SizedBox(height: 12),
        SizedBox(height: 520, child: map),
        const SizedBox(height: 12),
        side,
      ],
    );
  }

  /// Centro y zoom que encuadran las regiones (con margen) en [size].
  static (LatLng, double) _camera(List<LatLng> points, Size size) {
    if (points.isEmpty || size.isEmpty) return (const LatLng(-33.5, -70.6), 4);
    var minLat = points.first.latitude;
    var maxLat = minLat;
    var minLng = points.first.longitude;
    var maxLng = minLng;
    for (final p in points) {
      minLat = math.min(minLat, p.latitude);
      maxLat = math.max(maxLat, p.latitude);
      minLng = math.min(minLng, p.longitude);
      maxLng = math.max(maxLng, p.longitude);
    }
    double worldY(double lat) {
      final r = lat * math.pi / 180;
      return (1 - math.log(math.tan(r) + 1 / math.cos(r)) / math.pi) / 2;
    }

    final spanY = (worldY(minLat) - worldY(maxLat)).abs();
    final spanX = (maxLng - minLng) / 360;
    double fit(double pixels, double span) =>
        span <= 0 ? 7 : math.log(pixels / (256 * span)) / math.ln2;
    final zoom = math
        .min(
          fit(size.height - 120, spanY),
          fit(size.width - 120, spanX),
        )
        .clamp(3.5, 7.0);
    return (LatLng((minLat + maxLat) / 2, (minLng + maxLng) / 2), zoom);
  }

  Marker _marker(
    RegionSummary row,
    ChileRegion region,
    int top, {
    required bool isTop,
  }) {
    final ratio = row.prospects / top;
    final size = 24 + 22 * math.sqrt(ratio);
    final selected = row.code == _selected;
    return Marker(
      point: LatLng(region.lat, region.lng),
      width: size + 16,
      height: size + 16,
      child: RepaintBoundary(
        child: Semantics(
          button: true,
          label: '${row.name}: ${row.prospects} ${widget.noun}',
          child: Tooltip(
            message: '${row.name}: ${row.prospects}',
            child: GestureDetector(
              key: ValueKey('region-${row.code}'),
              onTap: () {
                _select(row);
                widget.onOpen(row);
              },
              child: _Bubble(
                size: size,
                color: _heat(math.sqrt(ratio)),
                count: row.prospects,
                pulse: isTop,
                selected: selected,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Burbuja de una región. La mayor emite una onda suave si hay efectos.
class _Bubble extends StatefulWidget {
  const _Bubble({
    required this.size,
    required this.color,
    required this.count,
    required this.pulse,
    required this.selected,
  });

  final double size;
  final Color color;
  final int count;
  final bool pulse;
  final bool selected;

  @override
  State<_Bubble> createState() => _BubbleState();
}

class _BubbleState extends State<_Bubble> with SingleTickerProviderStateMixin {
  AnimationController? _ctrl;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final on = widget.pulse && Motion.effectsEnabled(context);
    if (on && _ctrl == null) {
      _ctrl = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 2400),
      )..repeat();
    } else if (!on && _ctrl != null) {
      _ctrl!.dispose();
      _ctrl = null;
    }
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bubble = AnimatedContainer(
      duration: Motion.of(context, Motion.base),
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: widget.color.withValues(alpha: 0.88),
        border: Border.all(
          color: widget.selected ? NereusTokens.hydroLime : Colors.white,
          width: widget.selected ? 3.5 : 2,
        ),
        boxShadow: [
          BoxShadow(
            color: widget.color.withValues(alpha: 0.35),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Center(
        child: Text(
          '${widget.count}',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
    );
    final ctrl = _ctrl;
    if (ctrl == null) return Center(child: bubble);
    return AnimatedBuilder(
      animation: ctrl,
      child: bubble,
      builder: (_, child) => CustomPaint(
        painter: _RipplePainter(ctrl.value, widget.color, widget.size),
        child: Center(child: child),
      ),
    );
  }
}

class _RipplePainter extends CustomPainter {
  _RipplePainter(this.t, this.color, this.base);
  final double t;
  final Color color;
  final double base;

  @override
  void paint(Canvas canvas, Size size) {
    final r = base / 2 + (size.shortestSide / 2 - base / 2) * t;
    canvas.drawCircle(
      size.center(Offset.zero),
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color.withValues(alpha: 0.5 * (1 - t)),
    );
  }

  @override
  bool shouldRepaint(_RipplePainter old) => old.t != t;
}

class _Legend extends StatelessWidget {
  const _Legend({required this.noun});

  final String noun;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Menos', style: TextStyle(fontSize: 10)),
            const SizedBox(width: 6),
            Container(
              width: 70,
              height: 8,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                gradient: LinearGradient(
                  colors: [_heat(0), _heat(0.5), _heat(1)],
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text('Más $noun', style: const TextStyle(fontSize: 10)),
          ],
        ),
      ),
    );
  }
}

class _StatsStrip extends StatelessWidget {
  const _StatsStrip({
    required this.noun,
    required this.ranking,
    required this.unplaced,
  });

  final String noun;
  final List<RegionSummary> ranking;
  final RegionSummary? unplaced;

  @override
  Widget build(BuildContext context) {
    final placed = ranking.fold<int>(0, (a, r) => a + r.prospects);
    final missing = unplaced?.prospects ?? 0;
    final top = ranking.firstOrNull;
    Widget stat(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: NereusTokens.inkMuted,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
    return Row(
      children: [
        stat('Regiones con $noun', '${ranking.length} de 16'),
        stat('Ubicados en el mapa', '$placed'),
        stat('Sin región', '$missing'),
        stat(
          'Región líder',
          top == null
              ? '—'
              : '${chileRegion(top.code)?.short ?? top.name} · ${top.prospects}',
        ),
      ],
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({
    required this.noun,
    required this.nounOne,
    required this.openLabel,
    required this.emptyText,
    required this.detail,
    required this.rowDetail,
    required this.ranking,
    required this.unplaced,
    required this.selected,
    required this.onSelect,
    required this.onOpen,
  });

  final String noun;
  final String nounOne;
  final String openLabel;
  final String emptyText;
  final String Function(RegionSummary row) detail;
  final String Function(RegionSummary row) rowDetail;
  final List<RegionSummary> ranking;
  final RegionSummary? unplaced;
  final RegionSummary? selected;
  final ValueChanged<RegionSummary> onSelect;
  final ValueChanged<RegionSummary> onOpen;

  @override
  Widget build(BuildContext context) {
    final missing = unplaced;
    final top = ranking.isEmpty ? 1 : ranking.first.prospects;
    final sel = selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (sel != null)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: NereusTokens.surface2,
              borderRadius: BorderRadius.circular(NereusTokens.radiusMd),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sel.name,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  detail(sel),
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 8),
                FilledButton.tonal(
                  onPressed: () => onOpen(sel),
                  child: Text(openLabel),
                ),
              ],
            ),
          ),
        if (missing != null && missing.prospects > 0)
          Card(
            child: ListTile(
              leading: const Icon(Icons.wrong_location_outlined),
              title: Text(
                missing.prospects == 1
                    ? '1 $nounOne sin región'
                    : '${missing.prospects} $noun sin región',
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
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(emptyText),
          ),
        for (final (index, row) in ranking.indexed)
          InkWell(
            onTap: () => onSelect(row),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 22, child: Text('${index + 1}')),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          chileRegion(row.code)?.short ?? row.name,
                          style: TextStyle(
                            fontWeight: row.code == selected?.code
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        TweenAnimationBuilder<double>(
                          tween: Tween(end: row.prospects / top),
                          duration: Motion.of(context, Motion.slow),
                          curve: Motion.baseCurve,
                          builder: (_, v, _) => FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: v.clamp(0.02, 1),
                            child: DecoratedBox(
                              decoration: waterFill(
                                from: NereusTokens.hydroBlue,
                                to: NereusTokens.mint,
                                radius: 3,
                              ),
                              child: const SizedBox(height: 6),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          rowDetail(row),
                          style: const TextStyle(
                            fontSize: 11,
                            color: NereusTokens.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${row.prospects}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
