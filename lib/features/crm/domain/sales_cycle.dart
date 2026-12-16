import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_requirement.dart';

enum SalesStep {
  prospecto('Prospecto'),
  requerimiento('Requerimiento'),
  oportunidad('Oportunidad'),
  cotizacion('Cotización'),
  aceptada('Aceptada'),
  cliente('Cliente');

  const SalesStep(this.label);

  final String label;
}

enum SalesStepState { done, current, pending }

class SalesCycle {
  const SalesCycle(this.states, this.current);

  final Map<SalesStep, SalesStepState> states;

  /// Paso que toca ahora; nulo si ya es cliente o el prospecto está cerrado.
  final SalesStep? current;
}

/// `true` si el último requerimiento registrado se cerró como "no procede".
bool latestRequirementDiscarded(List<LeadRequirementItem> history) {
  for (final item in history) {
    if (item.outcome != 'with_requirement') continue;
    return item.isClosed && item.closeResult == 'no_procede';
  }
  return false;
}

/// Ciclo de venta según datos reales. [history] va del más reciente al más
/// antiguo; [quoteStatuses] son los estados de las cotizaciones del prospecto.
SalesCycle salesCycle(
  LeadItem lead, {
  List<LeadRequirementItem> history = const [],
  Iterable<String> quoteStatuses = const [],
}) {
  final done = <SalesStep, bool>{
    SalesStep.prospecto: true,
    SalesStep.requerimiento:
        lead.requirementOutcome == 'with_requirement' &&
        !latestRequirementDiscarded(history),
    SalesStep.oportunidad: lead.hasOpportunity,
    SalesStep.cotizacion: quoteStatuses.isNotEmpty,
    SalesStep.aceptada: quoteStatuses.contains('accepted'),
    SalesStep.cliente: lead.status == 'CONVERTED',
  };
  // El siguiente paso va después del último logrado: no se retrocede por un
  // dato antiguo que falte.
  SalesStep? current;
  if (!lead.isClosed) {
    final last = SalesStep.values.lastIndexWhere((step) => done[step]!);
    if (last + 1 < SalesStep.values.length) {
      current = SalesStep.values[last + 1];
    }
  }
  return SalesCycle({
    for (final step in SalesStep.values)
      step: done[step]!
          ? SalesStepState.done
          : step == current
          ? SalesStepState.current
          : SalesStepState.pending,
  }, current);
}
