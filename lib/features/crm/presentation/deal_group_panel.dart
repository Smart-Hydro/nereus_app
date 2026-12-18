import 'package:flutter/material.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';

/// Panel con las oportunidades de un grupo de Indicadores. Lateral en
/// escritorio y hoja en móvil. Tocar una oportunidad la abre.
Future<void> showDealGroupPanel(
  BuildContext context, {
  required String title,
  required List<OpportunityItem> deals,
  required ValueChanged<String> onOpen,
  String? definition,
}) {
  Widget body(BuildContext context) => _DealPanel(
    title: title,
    deals: deals,
    definition: definition,
    onOpen: (id) {
      Navigator.of(context).pop();
      onOpen(id);
    },
  );
  if (MediaQuery.sizeOf(context).width >= 960) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black26,
      builder: (context) => Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          child: SizedBox(
            width: 420,
            height: double.infinity,
            child: body(context),
          ),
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
      child: body(context),
    ),
  );
}

class _DealPanel extends StatelessWidget {
  const _DealPanel({
    required this.title,
    required this.deals,
    required this.onOpen,
    this.definition,
  });

  final String title;
  final List<OpportunityItem> deals;
  final ValueChanged<String> onOpen;
  final String? definition;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    final total = deals.fold<double>(0, (s, d) => s + d.estimatedValue);
    final n = deals.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: 'Cerrar',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(
            '$n oportunidad${n == 1 ? '' : 'es'} · ${clp(total)}',
            style: TextStyle(fontSize: 13, color: muted),
          ),
        ),
        if (definition != null && definition!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              definition!,
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ),
        const Divider(height: 1),
        Expanded(
          child: deals.isEmpty
              ? Center(
                  child: Text(
                    'Sin oportunidades.',
                    style: TextStyle(color: muted),
                  ),
                )
              : ListView.separated(
                  itemCount: deals.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final d = deals[i];
                    return ListTile(
                      onTap: () => onOpen(d.id),
                      title: Text(
                        d.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        [
                          if ((d.clientName ?? '').isNotEmpty) d.clientName!,
                          if ((d.stageName ?? '').isNotEmpty) d.stageName!,
                          if ((d.assignedToName ?? '').isNotEmpty)
                            d.assignedToName!,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Text(
                        d.estimatedValue > 0
                            ? clp(d.estimatedValue)
                            : 'Sin valor',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: d.estimatedValue > 0 ? null : muted,
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
