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

  /// Los `null` van explícitos: así el PATCH limpia la planta o el referidor.
  Map<String, dynamic> toBody() {
    final referral = originType == referralOrigin;
    return {
      'client': clientId,
      'plant': clientId == null ? null : plantId,
      'origin_type': originType,
      'referred_by_client': referral ? referredById : null,
      'referred_by_name': referral ? referredByName : '',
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
