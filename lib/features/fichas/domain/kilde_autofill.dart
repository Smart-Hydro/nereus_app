import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/customers/domain/client_models.dart';

/// Datos que el CRM ya tiene y que el formulario Kilde repetía a mano.
///
/// Cada entrada liga el id de una pregunta con el dato de donde sale. El
/// cliente manda sobre el prospecto, y el prospecto sobre la oportunidad.
/// Solo se completan respuestas vacías: lo que alguien escribió no se pisa.
Map<String, Object?> kildeAutofill({
  OpportunityItem? deal,
  LeadItem? lead,
  ClientItem? client,
  String? executive,
}) {
  String? pick(List<String?> values) {
    for (final value in values) {
      final text = value?.trim() ?? '';
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  final contact = lead == null ? null : lead.name;
  final leadCompany = lead == null ? null : (lead.company ?? lead.name);
  final values = <String, String?>{
    'ejecutivo': pick([deal?.assignedToName, lead?.assignedToName, executive]),
    'cliente_empresa': pick([client?.name, leadCompany, deal?.clientName]),
    'cliente_contacto': pick([contact]),
    'cliente_correo': pick([lead?.email, client?.email]),
    'cliente_celular': pick([lead?.phone, client?.phone]),
    'cliente_region': pick([client?.region, lead?.region, deal?.region]),
    'cliente_comuna': pick([client?.commune, lead?.commune]),
    'cliente_sector': pick([client?.sector]),
  };
  return {
    for (final entry in values.entries)
      if (entry.value != null) entry.key: entry.value,
  };
}

/// Copia los datos conocidos a las respuestas que siguen vacías.
Map<String, Object?> fillBlankAnswers(
  Map<String, Object?> answers,
  Map<String, Object?> known,
) {
  final result = {...answers};
  for (final entry in known.entries) {
    final current = result[entry.key];
    if (current == null || '$current'.trim().isEmpty) {
      result[entry.key] = entry.value;
    }
  }
  return result;
}
