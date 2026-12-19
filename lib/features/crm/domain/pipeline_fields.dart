import 'package:flutter/foundation.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';

/// Códigos de región que entrega el API (`Opportunity.location`).
const chileRegions = <String, String>{
  'ARICA_PARINACOTA': 'Arica y Parinacota',
  'TARAPACA': 'Tarapacá',
  'ANTOFAGASTA': 'Antofagasta',
  'ATACAMA': 'Atacama',
  'COQUIMBO': 'Coquimbo',
  'VALPARAISO': 'Valparaíso',
  'METROPOLITANA': 'Metropolitana de Santiago',
  'OHIGGINS': "O'Higgins",
  'MAULE': 'Maule',
  'NUBLE': 'Ñuble',
  'BIOBIO': 'Biobío',
  'ARAUCANIA': 'La Araucanía',
  'LOS_RIOS': 'Los Ríos',
  'LOS_LAGOS': 'Los Lagos',
  'AYSEN': 'Aysén',
  'MAGALLANES': 'Magallanes',
};

@immutable
class OpportunityExtras {
  const OpportunityExtras({
    this.points = 0,
    this.region = '',
    this.commune = '',
    this.sectorId,
    this.requiresSurvey = true,
  });

  /// Si no hay levantamiento completo, no se puede cotizar.
  final bool requiresSurvey;
  final int points;
  final String region;
  final String commune;
  final String? sectorId;

  Map<String, dynamic> toBody() => {
    'points_count': points,
    'location': region,
    'commune': commune,
    'sector': sectorId,
    'requires_survey': requiresSurvey,
  };
}

enum PipelineSort { recent, points, value }

@immutable
class PipelineFilter {
  const PipelineFilter({
    this.minPoints = 0,
    this.region,
    this.sectorId,
    this.sort = PipelineSort.recent,
  });

  final int minPoints;
  final String? region;
  final String? sectorId;
  final PipelineSort sort;

  PipelineFilter copyWith({
    int? minPoints,
    String? Function()? region,
    String? Function()? sectorId,
    PipelineSort? sort,
  }) => PipelineFilter(
    minPoints: minPoints ?? this.minPoints,
    region: region != null ? region() : this.region,
    sectorId: sectorId != null ? sectorId() : this.sectorId,
    sort: sort ?? this.sort,
  );

  List<OpportunityItem> apply(List<OpportunityItem> items) {
    final rows = [
      for (final item in items)
        if (item.pointsCount >= minPoints &&
            (region == null || item.region == region) &&
            (sectorId == null || item.sectorId == sectorId))
          item,
    ];
    switch (sort) {
      case PipelineSort.recent:
        break;
      case PipelineSort.points:
        rows.sort((a, b) => b.pointsCount.compareTo(a.pointsCount));
      case PipelineSort.value:
        rows.sort((a, b) => b.estimatedValue.compareTo(a.estimatedValue));
    }
    return rows;
  }
}
