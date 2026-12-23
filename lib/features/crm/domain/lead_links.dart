import 'package:flutter/foundation.dart';
import 'package:nereus_app/core/json_util.dart';

/// Origen estable del prospecto (`Lead.origin_type` en el API).
const leadOriginLabels = <String, String>{
  'SITE_WEB': 'Sitio Web',
  'FAIR': 'Feria',
  'TENDER': 'Licitación',
  'REFERRAL': 'Referido',
  'OTHER': 'Otro',
};

const referralOrigin = 'REFERRAL';

/// Qué es el contacto para la empresa (`Lead.relation_type` en el API).
const leadRelationLabels = <String, String>{
  'CONTACT': 'Contacto',
  'PROSPECT': 'Prospecto',
  'B2B': 'Empresa B2B',
  'CLIENT': 'Cliente',
  'SUPPLIER': 'Proveedor',
  'REFERRER': 'Referente',
  'PARTNER': 'Socio',
  'OTHER': 'Otro',
};

/// Los contactos de la agenda que aún no son prospectos.
const contactRelation = 'CONTACT';

/// Solo los prospectos entran al Kanban, la lista y los indicadores.
const defaultRelation = 'PROSPECT';

/// Empresa, planta y origen de un prospecto.
@immutable
class LeadLinks {
  const LeadLinks({
    this.clientId,
    this.clientName,
    this.plantId,
    this.plantName,
    this.originType = '',
    this.referredById,
    this.referredByClientName,
    this.referredByName = '',
    this.relationType = defaultRelation,
    this.referredByRelation = '',
    this.googleContactId = '',
  });

  factory LeadLinks.fromJson(Map<String, dynamic> json) {
    return LeadLinks(
      clientId: asStringOrNull(json['client']),
      clientName: asStringOrNull(json['client_name']),
      plantId: asStringOrNull(json['plant']),
      plantName: asStringOrNull(json['plant_name']),
      originType: asString(json['origin_type']),
      referredById: asStringOrNull(json['referred_by_client']),
      referredByClientName: asStringOrNull(json['referred_by_client_name']),
      referredByName: asString(json['referred_by_name']),
      relationType: asString(
        json['relation_type'],
        fallback: defaultRelation,
      ),
      referredByRelation: asString(json['referred_by_relation']),
      googleContactId: asString(json['google_contact_id']),
    );
  }

  final String? clientId;
  final String? clientName;
  final String? plantId;
  final String? plantName;
  final String originType;
  final String? referredById;
  final String? referredByClientName;
  final String referredByName;

  /// Prospecto, cliente, proveedor, etc.
  final String relationType;

  /// Qué es quien refiere (no siempre es cliente).
  final String referredByRelation;

  /// Contacto de Google vinculado; vacío si no se copió ni se importó.
  final String googleContactId;

  /// Quién refirió, con su relación si se indicó («Ferretería Norte (Proveedor)»).
  String get referredByLabel {
    final who = (referredByClientName ?? '').isNotEmpty
        ? referredByClientName!
        : referredByName;
    if (who.isEmpty) return '';
    final relation = leadRelationLabels[referredByRelation];
    return relation == null ? who : '$who ($relation)';
  }

  /// Los `null` van explícitos: así el PATCH limpia la planta o el referidor.
  Map<String, dynamic> toBody() {
    final referral = originType == referralOrigin;
    return {
      'client': clientId,
      'plant': clientId == null ? null : plantId,
      'origin_type': originType,
      'referred_by_client': referral ? referredById : null,
      'referred_by_name': referral ? referredByName : '',
      'relation_type': relationType,
      'referred_by_relation': referral ? referredByRelation : '',
    };
  }
}

@immutable
class CompanyOption {
  const CompanyOption({
    required this.id,
    required this.name,
    this.dni,
    this.isProspect = false,
  });

  factory CompanyOption.fromJson(Map<String, dynamic> json) {
    return CompanyOption(
      id: asString(json['id']),
      name: asString(json['name'], fallback: 'Sin nombre'),
      dni: asStringOrNull(json['dni']),
      isProspect: json['commercial_status'] == 'PROSPECT',
    );
  }

  final String id;
  final String name;
  final String? dni;
  final bool isProspect;
}

@immutable
class PlantOption {
  const PlantOption({required this.id, required this.name});

  factory PlantOption.fromJson(Map<String, dynamic> json) {
    return PlantOption(
      id: asString(json['id']),
      name: asString(json['name'], fallback: 'Planta'),
    );
  }

  final String id;
  final String name;
}
