import 'package:flutter/foundation.dart';

/// Embudo acumulado de `GET /api/crm/leads/funnel/` (contrato real).
@immutable
class LeadFunnel {
  const LeadFunnel({
    this.prospects,
    this.contacted,
    this.withRequirement,
    this.withOpportunity,
    this.withSurvey,
    this.quoted,
    this.won,
    this.lost,
  });

  final int? prospects;
  final int? contacted;
  final int? withRequirement;
  final int? withOpportunity;
  final int? withSurvey;
  final int? quoted;
  final int? won;
  final int? lost;

  factory LeadFunnel.fromJson(Map<String, dynamic> json) => LeadFunnel(
    prospects: _int(json['prospects_count']),
    contacted: _int(json['contacted_count']),
    withRequirement: _int(json['with_requirement_count']),
    withOpportunity: _int(json['with_opportunity_count']),
    withSurvey: _int(json['with_survey_count']),
    quoted: _int(json['quoted_count']),
    won: _int(json['won_count']),
    lost: _int(json['lost_count']),
  );

  static int? _int(Object? value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }
}

/// Etapa del embudo. [filterKey] es el filtro de Prospectos al tocarla
/// (null = no filtra, porque el dato no está en la lista).
@immutable
class FunnelStage {
  const FunnelStage(this.label, this.count, this.filterKey);

  final String label;
  final int? count;
  final String? filterKey;
}

/// Etapas en orden del flujo de venta.
List<FunnelStage> funnelStages(LeadFunnel f) => [
  FunnelStage('Prospectos', f.prospects, 'ALL'),
  FunnelStage('Contactados', f.contacted, 'CONTACTED_ONLY'),
  FunnelStage('Con requerimiento', f.withRequirement, 'WITH_REQUIREMENT'),
  FunnelStage('Con oportunidad', f.withOpportunity, 'WITH_OPPORTUNITY'),
  FunnelStage('Cotizados', f.quoted, null),
  FunnelStage('Ganados', f.won, 'CONVERTED'),
];
