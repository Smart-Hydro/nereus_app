import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_board.dart';
import 'package:nereus_app/features/crm/domain/lead_performance.dart';
import 'package:nereus_app/features/crm/domain/lead_priority.dart';
import 'package:nereus_app/features/crm/presentation/kpi_widgets.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

/// Máximo de prospectos del panel con rendimiento cargado (evita N peticiones).
const indicatorPanelPerformanceLimit = 8;

/// Panel con los prospectos de un grupo de Indicadores. Lateral en escritorio y
/// hoja en móvil. Solo pide rendimiento de los primeros de la lista.
Future<void> showIndicatorGroupPanel(
  BuildContext context, {
  required String title,
  required List<LeadItem> leads,
  required ValueChanged<String> onOpenLead,
  String? definition,
  int? total,
}) {
  final body = _GroupPanel(
    title: title,
    leads: leads,
    onOpenLead: onOpenLead,
    definition: definition,
    total: total,
  );
  if (MediaQuery.sizeOf(context).width >= 960) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black26,
      builder: (context) => Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          child: SizedBox(width: 420, height: double.infinity, child: body),
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.9,
      child: body,
    ),
  );
}

class _GroupPanel extends StatelessWidget {
  const _GroupPanel({
    required this.title,
    required this.leads,
    required this.onOpenLead,
    this.definition,
    this.total,
  });

  final String title;
  final List<LeadItem> leads;
  final ValueChanged<String> onOpenLead;

  /// Qué mide el indicador y cómo se calcula.
  final String? definition;

  /// Total de prospectos del rango, para mostrar el porcentaje.
  final int? total;

  String _summaryLine() {
    final n = leads.length;
    final count = '$n prospecto${n == 1 ? '' : 's'}';
    final t = total;
    if (t == null || t == 0) return count;
    final pct = (n * 100 / t).round();
    return '$count · $pct % de los $t del rango';
  }

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar',
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  leads.isEmpty
                      ? 'Sin prospectos en este grupo dentro del rango.'
                      : _summaryLine(),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (definition != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    definition!,
                    style: TextStyle(fontSize: 12, height: 1.35, color: muted),
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 4),
              itemCount: leads.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) => _PanelRow(
                lead: leads[i],
                // El rendimiento se pide solo para los primeros (evita N
                // peticiones); el resto muestra estado y prioridad.
                withPerformance: i < indicatorPanelPerformanceLimit,
                onOpen: () {
                  Navigator.of(context).pop();
                  onOpenLead(leads[i].id);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PanelRow extends ConsumerWidget {
  const _PanelRow({
    required this.lead,
    required this.onOpen,
    required this.withPerformance,
  });

  final LeadItem lead;
  final VoidCallback onOpen;
  final bool withPerformance;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muted = inkOf(context);
    final perf = withPerformance
        ? ref.watch(leadPerformanceProvider(lead.id))
        : null;
    final company = (lead.company ?? '').trim();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lead.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (company.isNotEmpty)
                  Text(
                    company,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                Text(
                  perf == null ? _statusLine(lead) : _performanceLine(perf),
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ],
            ),
          ),
          TextButton(onPressed: onOpen, child: const Text('Abrir ficha')),
        ],
      ),
    );
  }

  static String _statusLine(LeadItem lead) => [
    leadStatusLabel(lead.status),
    LeadPriority.of(lead.priority).label,
  ].join(' · ');

  static String _performanceLine(AsyncValue<LeadPerformance> perf) {
    if (perf.isLoading && !perf.hasValue) return 'Cargando rendimiento…';
    final p = perf.value;
    if (p == null) return 'Sin dato de rendimiento';
    final parts = [
      if (p.daysOpen != null) '${p.daysOpen} días abierto',
      if (p.daysToFirstContact != null)
        '${p.daysToFirstContact} días al primer contacto',
      if (p.contactsCount != null) '${p.contactsCount} contactos',
    ];
    return parts.isEmpty ? 'Sin dato de rendimiento' : parts.join(' · ');
  }
}
