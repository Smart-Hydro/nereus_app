import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_board.dart';
import 'package:nereus_app/features/crm/domain/lead_performance.dart';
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
}) {
  final body = _GroupPanel(
    title: title,
    leads: leads,
    onOpenLead: onOpenLead,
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
  });

  final String title;
  final List<LeadItem> leads;
  final ValueChanged<String> onOpenLead;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    final shown = leads.take(indicatorPanelPerformanceLimit).toList();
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
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              leads.isEmpty
                  ? 'Sin prospectos en este grupo dentro del rango.'
                  : '${leads.length} prospecto${leads.length == 1 ? '' : 's'}'
                        '${leads.length > shown.length ? ' · se muestran los primeros ${shown.length} con rendimiento' : ''}',
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 4),
              itemCount: shown.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) => _PanelRow(
                lead: shown[i],
                onOpen: () {
                  Navigator.of(context).pop();
                  onOpenLead(shown[i].id);
                },
              ),
            ),
          ),
          if (leads.length > shown.length)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'Los demás se ven en la lista de Prospectos con este mismo filtro.',
                style: TextStyle(fontSize: 12, color: muted),
              ),
            ),
        ],
      ),
    );
  }
}

class _PanelRow extends ConsumerWidget {
  const _PanelRow({required this.lead, required this.onOpen});

  final LeadItem lead;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muted = inkOf(context);
    final perf = ref.watch(leadPerformanceProvider(lead.id));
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
                  _performanceLine(perf),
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
