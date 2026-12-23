import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/polling/foreground_poll.dart';
import 'package:nereus_app/features/catalog/providers/journey_providers.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';
import 'package:nereus_app/features/crm/providers/lead_records_providers.dart';
import 'package:nereus_app/features/devices/providers/devices_provider.dart';

/// Detalle vivo de un prospecto, para que la ficha abierta se actualice.
final leadDetailProvider = FutureProvider.autoDispose.family<LeadItem, String>((
  ref,
  id,
) {
  return ref.watch(crmRepositoryProvider).lead(id);
}, retry: nereusNoRetry);

/// Toda la agenda: contactos, prospectos y demás tipos.
final agendaContactsProvider = FutureProvider.autoDispose<List<LeadItem>>((
  ref,
) {
  return ref.watch(crmRepositoryProvider).leads(agenda: true);
}, retry: nereusNoRetry);

/// Sube con cada cambio; lo escucha lo que guarda datos fuera de un provider
/// (el historial paginado de la ficha).
final crmRevisionProvider = NotifierProvider<CrmRevision, int>(CrmRevision.new);

class CrmRevision extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

/// Único punto de refresco tras cambiar prospectos, oportunidades u orígenes.
/// Invalidar conserva el valor anterior mientras llega el nuevo (sin parpadeo)
/// y solo vuelve a pedir lo que está en pantalla.
void refreshCrm(WidgetRef ref) {
  // Lista, kanban, indicadores y ficha.
  ref.invalidate(leadsProvider);
  ref.invalidate(agendaContactsProvider);
  ref.invalidate(leadDetailProvider);
  ref.invalidate(leadSourcesProvider);
  // Historial, rendimiento, agenda y calendario.
  ref.read(crmRevisionProvider.notifier).bump();
  ref.invalidate(leadPerformanceProvider);
  ref.invalidate(calendarEventsProvider);
  // Indicadores, embudo, resumen semanal, pendientes y Hoy.
  ref.invalidate(crmSummaryProvider);
  ref.invalidate(kildeIndicatorsProvider);
  ref.invalidate(leadFunnelProvider);
  ref.invalidate(weeklySummaryProvider);
  ref.invalidate(myPendingProvider);
  ref.invalidate(todayActivitiesProvider);
  // Notas, archivos, mapa y cotizaciones de la ficha.
  ref.invalidate(leadNotesProvider);
  ref.invalidate(leadFilesProvider);
  ref.invalidate(leadFileSearchProvider);
  ref.invalidate(leadFileTagsProvider);
  ref.invalidate(leadRegionsProvider);
  ref.invalidate(opportunityQuotesProvider);
  // Pipeline y empresas.
  ref.invalidate(opportunitiesProvider);
  ref.invalidate(clientsProvider);
  ref.invalidate(customerClientsProvider);
}
