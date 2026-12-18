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
      SalesStep.requerimiento => ('Registrar requerimiento', onRegister),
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
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final step in SalesStep.values)
              _StepChip(step: step, state: cycle.states[step]!),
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

class _StepChip extends StatelessWidget {
  const _StepChip({required this.step, required this.state});

  final SalesStep step;
  final SalesStepState state;

  @override
  Widget build(BuildContext context) {
    final tone = NereusTokens.readable(context, NereusTokens.hydroBlue);
    final (icon, status) = switch (state) {
      SalesStepState.done => (Icons.check_circle_rounded, 'hecho'),
      SalesStepState.current => (Icons.radio_button_checked, 'actual'),
      SalesStepState.pending => (Icons.radio_button_unchecked, 'pendiente'),
    };
    final active = state != SalesStepState.pending;
    return Semantics(
      label: '${step.label}: $status',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: state == SalesStepState.current
              ? tone.withValues(alpha: 0.12)
              : null,
          borderRadius: BorderRadius.circular(NereusTokens.radiusMd),
          border: Border.all(
            color: state == SalesStepState.current
                ? tone
                : NereusTokens.hairline(context),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: active ? tone : null),
            const SizedBox(width: 4),
            Text(
              step.label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: state == SalesStepState.current
                    ? FontWeight.w700
                    : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
