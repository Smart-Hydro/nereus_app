/// Región de Chile: código oficial del API y centroide aproximado para el mapa.
typedef ChileRegion = ({
  String code,
  String name,
  String short,
  double lat,
  double lng,
});

/// Las 16 regiones, de norte a sur.
const chileRegions = <ChileRegion>[
  (
    code: 'XV',
    name: 'Arica y Parinacota',
    short: 'Arica y Parinacota',
    lat: -18.50,
    lng: -69.65,
  ),
  (code: 'I', name: 'Tarapacá', short: 'Tarapacá', lat: -20.20, lng: -69.35),
  (
    code: 'II',
    name: 'Antofagasta',
    short: 'Antofagasta',
    lat: -23.45,
    lng: -69.20,
  ),
  (code: 'III', name: 'Atacama', short: 'Atacama', lat: -27.45, lng: -69.95),
  (code: 'IV', name: 'Coquimbo', short: 'Coquimbo', lat: -30.65, lng: -70.95),
  (
    code: 'V',
    name: 'Valparaíso',
    short: 'Valparaíso',
    lat: -32.85,
    lng: -71.20,
  ),
  (
    code: 'RM',
    name: 'Metropolitana de Santiago',
    short: 'Metropolitana',
    lat: -33.55,
    lng: -70.65,
  ),
  (
    code: 'VI',
    name: "Libertador General Bernardo O'Higgins",
    short: "O'Higgins",
    lat: -34.45,
    lng: -71.00,
  ),
  (code: 'VII', name: 'Maule', short: 'Maule', lat: -35.55, lng: -71.45),
  (code: 'XVI', name: 'Ñuble', short: 'Ñuble', lat: -36.65, lng: -71.95),
  (code: 'VIII', name: 'Biobío', short: 'Biobío', lat: -37.45, lng: -72.35),
  (
    code: 'IX',
    name: 'La Araucanía',
    short: 'La Araucanía',
    lat: -38.65,
    lng: -72.30,
  ),
  (code: 'XIV', name: 'Los Ríos', short: 'Los Ríos', lat: -39.95, lng: -72.55),
  (code: 'X', name: 'Los Lagos', short: 'Los Lagos', lat: -41.75, lng: -73.00),
  (
    code: 'XI',
    name: 'Aysén del General Carlos Ibáñez del Campo',
    short: 'Aysén',
    lat: -46.20,
    lng: -72.80,
  ),
  (
    code: 'XII',
    name: 'Magallanes y de la Antártica Chilena',
    short: 'Magallanes',
    lat: -52.40,
    lng: -71.80,
  ),
];

ChileRegion? chileRegion(String? code) {
  for (final region in chileRegions) {
    if (region.code == code) return region;
  }
  return null;
}
