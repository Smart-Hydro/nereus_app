import 'package:nereus_app/features/crm/domain/pipeline_fields.dart'
    as pipeline;
import 'package:nereus_app/features/customers/domain/chile_places.dart';

/// El prospecto guarda la región con código romano; la oportunidad, con el
/// código del Pipeline. Este es el puente entre ambos.
const _pipelineRegionOfLead = <String, String>{
  'XV': 'ARICA_PARINACOTA',
  'I': 'TARAPACA',
  'II': 'ANTOFAGASTA',
  'III': 'ATACAMA',
  'IV': 'COQUIMBO',
  'V': 'VALPARAISO',
  'RM': 'METROPOLITANA',
  'VI': 'OHIGGINS',
  'VII': 'MAULE',
  'XVI': 'NUBLE',
  'VIII': 'BIOBIO',
  'IX': 'ARAUCANIA',
  'XIV': 'LOS_RIOS',
  'X': 'LOS_LAGOS',
  'XI': 'AYSEN',
  'XII': 'MAGALLANES',
};

/// Región del Pipeline equivalente a la del prospecto ('' si no hay).
String pipelineRegionOfLead(String? leadRegion) =>
    _pipelineRegionOfLead[leadRegion] ?? '';

/// Región del prospecto equivalente a la del Pipeline ('' si no hay).
String leadRegionOfPipeline(String? pipelineRegion) {
  for (final entry in _pipelineRegionOfLead.entries) {
    if (entry.value == pipelineRegion) return entry.key;
  }
  return '';
}

/// Comunas de una región del Pipeline, en orden alfabético.
List<String> communesOfPipelineRegion(String? pipelineRegion) {
  final name = pipeline.chileRegions[pipelineRegion];
  if (name == null) return const [];
  return communesOfRegionName(name);
}

/// Comunas de una región del prospecto, en orden alfabético.
List<String> communesOfLeadRegion(String? leadRegion) =>
    communesOfPipelineRegion(pipelineRegionOfLead(leadRegion));

List<String> communesOfRegionName(String regionName) {
  final rows = [
    for (final place in chilePlaces)
      if (place.region == regionName) place.commune,
  ]..sort((a, b) => foldPlace(a).compareTo(foldPlace(b)));
  return rows;
}

/// La comuna tal como está en la lista de la región, o null si no pertenece.
String? matchCommune(List<String> options, String text) {
  final needle = foldPlace(text.trim());
  if (needle.isEmpty) return null;
  for (final option in options) {
    if (foldPlace(option) == needle) return option;
  }
  return null;
}

/// Comuna lista para guardar: la de la lista, vacía si no hay texto, o null si
/// el texto no es de la región (salvo que sea la que ya estaba guardada).
String? checkedCommune(
  List<String> options,
  String text, {
  String saved = '',
}) {
  final value = text.trim();
  if (value.isEmpty || options.isEmpty) return value;
  return matchCommune(options, value) ?? (value == saved ? value : null);
}
