import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_requirement.dart';
import 'package:nereus_app/features/crm/domain/sales_cycle.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';

/// Barra del ciclo de venta con el botón del siguiente paso.
class SalesCycleBar extends ConsumerWidget {
  const SalesCycleBar({
    required this.lead,
    required this.history,
    required this.onRegister,
    required this.onCreateDeal,
    required this.onOpenOpportunity,
    required this.onOpenClient,
    super.key,
  });

  final LeadItem lead;
  final List<LeadRequirementItem> history;

  /// Nulos cuando el usuario no puede escribir.
  final VoidCallback? onRegister;
  final VoidCallback? onCreateDeal;
  final ValueChanged<String> onOpenOpportunity;
  final ValueChanged<String> onOpenClient;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deals = <OpportunityItem>[];
    final statuses = <String>[];
    var loading = false;
    var failed = false;
    if (lead.hasOpportunity) {
      final all = ref.watch(opportunitiesProvider());
      loading = all.isLoading && !all.hasValue;
      failed = all.hasError && !all.hasValue;
      for (final deal in all.value ?? const <OpportunityItem>[]) {
        if (deal.leadId != lead.id) continue;
        deals.add(deal);
        final quotes = ref.watch(opportunityQuotesProvider(deal.id));
        loading = loading || (quotes.isLoading && !quotes.hasValue);
        failed = failed || (quotes.hasError && !quotes.hasValue);
        statuses.addAll([
          for (final quote in quotes.value ?? const <KildeQuote>[])
            quote.status,
        ]);
      }
    }
    final cycle = salesCycle(lead, history: history, quoteStatuses: statuses);
    final clientId = lead.convertedClientId ?? lead.links.clientId;
    final deal = deals.firstOrNull;

    final next = switch (cycle.current) {
      SalesStep.requerimiento => ('Registrar acción', onRegister),
      SalesStep.oportunidad => ('Crear oportunidad', onCreateDeal),
      SalesStep.cotizacion => (
        'Crear cotización',
        deal == null ? null : () => onOpenOpportunity(deal.id),
      ),
      SalesStep.aceptada => (
        'Ver cotización',
        deal == null ? null : () => onOpenOpportunity(deal.id),
      ),
      SalesStep.cliente => (
        'Ir a la oportunidad',
        deal == null ? null : () => onOpenOpportunity(deal.id),
      ),
      _ =>
        lead.status == 'CONVERTED' && clientId != null
            ? ('Ver cliente', () => onOpenClient(clientId))
            : (null, null),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Ciclo de venta', style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, step) in SalesStep.values.indexed)
              Expanded(
                child: _StepDot(
                  step: step,
                  state: cycle.states[step]!,
                  first: i == 0,
                  last: i == SalesStep.values.length - 1,
                ),
              ),
          ],
        ),
        if (loading) ...[
          const SizedBox(height: 8),
          const LinearProgressIndicator(minHeight: 2),
        ] else if (failed)
          Row(
            children: [
              const Expanded(
                child: Text('No pudimos cargar las cotizaciones.'),
              ),
              TextButton(
                onPressed: () {
                  ref.invalidate(opportunitiesProvider);
                  ref.invalidate(opportunityQuotesProvider);
                },
                child: const Text('Reintentar'),
              ),
            ],
          )
        else if (next.$1 != null && next.$2 != null) ...[
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            key: const ValueKey('sales-next-step'),
            onPressed: next.$2,
            icon: const Icon(Icons.arrow_forward_rounded, size: 16),
            style: const ButtonStyle(
              minimumSize: WidgetStatePropertyAll(Size(0, 44)),
            ),
            label: Text(next.$1!),
          ),
        ],
      ],
    );
  }
}

/// Un paso del ciclo: círculo unido por una línea al anterior y al siguiente.
/// Hecho = azul con check, actual = anillo con punto, pendiente = vacío.
class _StepDot extends StatelessWidget {
  const _StepDot({
    required this.step,
    required this.state,
    required this.first,
    required this.last,
  });

  final SalesStep step;
  final SalesStepState state;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final tone = NereusTokens.readable(context, NereusTokens.hydroBlue);
    final line = NereusTokens.hairline(context);
    final done = state == SalesStepState.done;
    final current = state == SalesStepState.current;
    final status = switch (state) {
      SalesStepState.done => 'hecho',
      SalesStepState.current => 'actual',
      SalesStepState.pending => 'pendiente',
    };
    Widget bar(bool visible, bool filled) => Expanded(
      child: Container(
        height: 2,
        color: !visible
            ? Colors.transparent
            : filled
            ? tone
            : line,
      ),
    );
    return Semantics(
      label: '${step.label}: $status',
      excludeSemantics: true,
      child: Column(
        children: [
          Row(
            children: [
              bar(!first, done || current),
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done ? tone : null,
                  border: Border.all(
                    color: done || current ? tone : line,
                    width: current ? 2.5 : 1.5,
                  ),
                ),
                child: done
                    ? const Icon(Icons.check, size: 14, color: Colors.white)
                    : current
                    ? Center(
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: tone,
                          ),
                        ),
                      )
                    : null,
              ),
              bar(!last, done),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              step.label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: current ? FontWeight.w700 : FontWeight.w500,
                color: current ? tone : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
