import 'package:flutter/material.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/theme/breakpoints.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/theme/kilde_icons.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/pipeline_indicators.dart';
import 'package:nereus_app/features/crm/presentation/quote_status_chip.dart';

/// Agenda del Pipeline: se elige un cliente y se ven sus oportunidades con
/// quién las lleva y qué sigue. Igual que la Agenda de Prospectos.
class PipelineAgendaView extends StatefulWidget {
  const PipelineAgendaView({
    super.key,
    required this.items,
    required this.stages,
    required this.onOpen,
  });

  final List<OpportunityItem> items;
  final List<OpportunityStageItem> stages;
  final ValueChanged<String> onOpen;

  @override
  State<PipelineAgendaView> createState() => _PipelineAgendaViewState();
}

class _Client {
  _Client(this.name);

  final String name;
  final deals = <OpportunityItem>[];

  double get openValue => deals
      .where((d) => !d.isWon && !d.isLost)
      .fold(0, (s, d) => s + d.estimatedValue);
}

List<_Client> _clientsOf(List<OpportunityItem> items) {
  final map = <String, _Client>{};
  for (final d in items) {
    final raw = (d.clientName ?? '').trim();
    final name = raw.isEmpty ? 'Sin cliente' : raw;
    map.putIfAbsent(name.toLowerCase(), () => _Client(name)).deals.add(d);
  }
  return map.values.toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}

class _PipelineAgendaViewState extends State<PipelineAgendaView> {
  String? _picked;

  @override
  Widget build(BuildContext context) {
    final clients = _clientsOf(widget.items);
    if (clients.isEmpty) {
      return const Center(child: Text('No hay clientes con este filtro.'));
    }
    final compact = context.isCompact;
    final selected =
        clients.where((c) => c.name == _picked).firstOrNull ??
        (compact ? null : clients.first);
    final list = ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 24),
      itemCount: clients.length,
      itemBuilder: (context, i) {
        final c = clients[i];
        return ListTile(
          selected: c.name == selected?.name,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(NereusTokens.radiusMd),
          ),
          title: Text(c.name, overflow: TextOverflow.ellipsis),
          subtitle: Text(
            c.deals.length == 1
                ? c.deals.first.title
                : '${c.deals.length} oportunidades',
            overflow: TextOverflow.ellipsis,
          ),
          onTap: () => setState(() => _picked = c.name),
        );
      },
    );
    final colors = stageColors(widget.stages);
    Widget detail(_Client c, {VoidCallback? onBack}) => _ClientCard(
      client: c,
      colors: colors,
      onOpen: widget.onOpen,
      onBack: onBack,
    );
    if (compact) {
      if (selected == null) return list;
      return detail(selected, onBack: () => setState(() => _picked = null));
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: 320, child: list),
        const VerticalDivider(width: 1),
        Expanded(child: detail(selected!)),
      ],
    );
  }
}

class _ClientCard extends StatelessWidget {
  const _ClientCard({
    required this.client,
    required this.colors,
    required this.onOpen,
    this.onBack,
  });

  final _Client client;
  final Map<String, Color> colors;
  final ValueChanged<String> onOpen;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        Row(
          children: [
            if (onBack != null)
              IconButton(
                tooltip: 'Volver a los clientes',
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
            Expanded(
              child: Text(
                client.name,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            '${client.deals.length} oportunidad'
            '${client.deals.length == 1 ? '' : 'es'} · '
            '${clp(client.openValue)} en juego',
            style: TextStyle(fontSize: 13, color: muted),
          ),
        ),
        for (final d in client.deals)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _DealRow(deal: d, color: colors[d.stageId], onOpen: onOpen),
          ),
      ],
    );
  }
}

class _DealRow extends StatelessWidget {
  const _DealRow({
    required this.deal,
    required this.color,
    required this.onOpen,
  });

  final OpportunityItem deal;
  final Color? color;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).brightness == Brightness.dark
        ? NereusTokens.darkMuted
        : NereusTokens.inkMuted;
    final tone = color ?? NereusTokens.hydroBlue;
    final facts = [
      ('Etapa', deal.stageName),
      ('Valor', deal.estimatedValue > 0 ? clp(deal.estimatedValue) : null),
      ('Responsable', deal.assignedToName),
      ('Contacto', deal.leadName),
      ('Próxima acción', deal.nextActionLabel),
      (
        'Cierre estimado',
        deal.expectedCloseDate == null
            ? null
            : NereusFormat.date(deal.expectedCloseDate),
      ),
    ];
    return GlassCard(
      onTap: () => onOpen(deal.id),
      padding: const EdgeInsets.all(12),
      semanticLabel: deal.title,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(
                color: tone.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          deal.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      if (deal.quoteCount > 0)
                        QuoteStatusChip(status: deal.latestQuoteStatus ?? ''),
                      if ((deal.surveyId ?? '').isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Tooltip(
                          message: 'Tiene levantamiento',
                          child: Icon(
                            KildeIcons.survey,
                            size: 16,
                            color: muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 28,
                    runSpacing: 8,
                    children: [
                      for (final (label, value) in facts)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              style: TextStyle(fontSize: 11, color: muted),
                            ),
                            Text(
                              (value ?? '').isEmpty ? 'Sin dato' : value!,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
