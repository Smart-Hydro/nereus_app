import 'package:nereus_app/features/fichas/domain/ficha_models.dart';

/// Formulario oficial de levantamiento Kilde (planilla «levantamiento
/// información», nereus_api#172). Cambiar el nombre crea una plantilla nueva:
/// la provisional queda para los levantamientos que ya la usan.
const kildeFormName = 'Levantamiento Kilde';

const _info = '1. Información del levantamiento';
const _cliente = '2. Cliente';
const _dga = '3. RES DGA 1238';
const _captacion = '4. Punto de captación';
const _instalacion = '5. Instalación';
const _evidencias = '6. Evidencias';

const _decimal = LevantamientoQuestionType.decimal;
const _fecha = LevantamientoQuestionType.date;
const _siNo = LevantamientoQuestionType.boolean;

LevantamientoQuestion _q(
  String group,
  String id,
  String label, {
  LevantamientoQuestionType type = LevantamientoQuestionType.text,
  bool required = false,
  List<String> options = const [],
}) => LevantamientoQuestion(
  id: id,
  label: label,
  type: type,
  required: required,
  options: options,
  group: group,
);

final _coordCaptacion = _q(
  _captacion,
  'coordenadas_captacion',
  'Coordenadas del punto de captación',
  type: LevantamientoQuestionType.location,
);

final _coordInstalacion = _q(
  _instalacion,
  'coordenadas_instalacion',
  'Coordenadas del lugar de instalación',
  type: LevantamientoQuestionType.location,
);

/// `pozo`, `caudal`, `profundidad`, `energia` y `conectividad` conservan su id
/// y siguen obligatorios: el API los lee al derivar a Strøm.
final kildeFormQuestions = <LevantamientoQuestion>[
  _q(_info, 'ejecutivo', 'Representante SmartHydro (colaborador interno)'),
  _q(_cliente, 'cliente_empresa', 'Nombre de la empresa'),
  _q(_cliente, 'cliente_contacto', 'Nombre del contacto'),
  _q(
    _cliente,
    'cliente_correo',
    'Correo',
    type: LevantamientoQuestionType.email,
  ),
  _q(
    _cliente,
    'cliente_celular',
    'Celular',
    type: LevantamientoQuestionType.phone,
  ),
  _q(_cliente, 'cliente_region', 'Región'),
  _q(_cliente, 'cliente_comuna', 'Comuna'),
  _q(_cliente, 'cliente_sector', 'Sector'),
  _q(_dga, 'dga_shac', 'SHAC'),
  _q(
    _dga,
    'dga_resolucion',
    'N° de resolución DGA 1238',
    type: LevantamientoQuestionType.integer,
  ),
  _q(_dga, 'dga_estandar', 'Estándar'),
  _q(
    _dga,
    'dga_fecha_diario_oficial',
    'Fecha de publicación en el Diario Oficial',
    type: _fecha,
  ),
  _q(
    _dga,
    'dga_plazo_instalacion',
    'Plazo de instalación del sistema de medición',
    type: _fecha,
  ),
  _q(
    _dga,
    'dga_plazo_transmision',
    'Plazo para comenzar la transmisión',
    type: _fecha,
  ),
  _q(_captacion, 'pozo', 'Nombre del punto de captación', required: true),
  _q(
    _captacion,
    'punto_tipo',
    'Tipo',
    type: LevantamientoQuestionType.select,
    options: const ['Pozo', 'Puntera', 'Noria', 'Superficial'],
  ),
  _coordCaptacion,
  _q(_captacion, 'calidad_agua', 'Calidad del agua'),
  _q(_captacion, 'tiene_daa', '¿Cuenta con DAA?', type: _siNo),
  _q(
    _captacion,
    'caudal',
    'Caudal otorgado (L/s)',
    type: _decimal,
    required: true,
  ),
  _q(
    _captacion,
    'profundidad',
    'Profundidad (m)',
    type: _decimal,
    required: true,
  ),
  _q(
    _captacion,
    'profundidad_bomba',
    'Profundidad de instalación de la bomba (m)',
    type: _decimal,
  ),
  _q(_captacion, 'nivel_estatico', 'Nivel estático (m)', type: _decimal),
  _q(_captacion, 'nivel_dinamico', 'Nivel dinámico (m)', type: _decimal),
  _q(
    _captacion,
    'diametro_salida_bomba',
    'Diámetro exterior de la salida de la bomba',
    type: _decimal,
  ),
  _q(
    _captacion,
    'tiene_sensor_flujo',
    '¿Cuenta con sensor de flujo?',
    type: _siNo,
  ),
  _q(
    _captacion,
    'distancia_aguas_arriba',
    'Distancia aguas arriba (de donde viene)',
    type: _decimal,
  ),
  _q(
    _captacion,
    'distancia_aguas_abajo',
    'Distancia aguas abajo (hacia donde va)',
    type: _decimal,
  ),
  _q(_captacion, 'otros_equipos', 'Otros equipos instalados'),
  _q(
    _instalacion,
    'energia',
    'Factibilidad eléctrica 220 V',
    type: LevantamientoQuestionType.select,
    required: true,
    options: const ['Sí', 'No'],
  ),
  _coordInstalacion,
  _q(_instalacion, 'energia_detalle', 'Detalle de la factibilidad eléctrica'),
  _q(
    _instalacion,
    'conectividad',
    'Factibilidad de red',
    type: LevantamientoQuestionType.multiselect,
    required: true,
    options: const ['2G', '3G', '4G', '5G', 'Ethernet', 'Otro'],
  ),
  _q(_instalacion, 'dias_instalacion', 'Días disponibles para la instalación'),
  _q(
    _instalacion,
    'horarios_instalacion',
    'Horarios disponibles para la instalación',
  ),
  _q(
    _instalacion,
    'requiere_documentacion',
    '¿Se requiere adjuntar documentación?',
    type: _siNo,
  ),
  _q(_instalacion, 'formato_pago', 'Formato de pago'),
  _q(_instalacion, 'tiene_bano', '¿Hay baño disponible?', type: _siNo),
  _q(
    _instalacion,
    'observaciones',
    'Observaciones (acceso, limpieza, calidad del agua, vandalismo, otro)',
  ),
  _q(
    _evidencias,
    'evidencias',
    'Evidencias: fotos, documentos, planos o lo que quieras adjuntar',
    type: LevantamientoQuestionType.file,
  ),
];

/// Preguntas de evidencia que se agregan a la plantilla que ya existe.
final kildeEvidenceQuestions = [
  for (final q in kildeFormQuestions)
    if (q.group == _evidencias) q,
];

/// Preguntas de evidencia de la primera versión (una por tipo de archivo).
/// Se reemplazan por el espacio libre `evidencias`; sus respuestas se juntan.
const legacyEvidenceIds = [
  'fotos_punto_captacion',
  'fotos_instalacion',
  'documentos',
];

/// Deja un levantamiento Kilde antiguo al día: agrega las coordenadas (junto
/// al punto de captación y a la instalación) y pone el espacio libre de
/// evidencias al final, quitando las preguntas de evidencia de la primera
/// versión. Null si no es del formulario Kilde o si ya está al día: los
/// levantamientos creados antes copiaron la plantilla sin esas preguntas.
List<LevantamientoQuestion>? withKildeEvidence(
  List<LevantamientoQuestion> questions,
) {
  final ids = {for (final q in questions) q.id};
  final isKilde = ids.contains('ejecutivo') && ids.contains('cliente_empresa');
  if (!isKilde) return null;
  final needsEvidence = !ids.contains(kildeEvidenceQuestions.first.id);
  final needsCoords =
      !ids.contains(_coordCaptacion.id) || !ids.contains(_coordInstalacion.id);
  if (!needsEvidence && !needsCoords) return null;
  final result = <LevantamientoQuestion>[];
  for (final q in questions) {
    if (legacyEvidenceIds.contains(q.id) && needsEvidence) continue;
    result.add(q);
    if (q.id == 'punto_tipo' && !ids.contains(_coordCaptacion.id)) {
      result.add(_coordCaptacion);
    }
    if (q.id == 'energia' && !ids.contains(_coordInstalacion.id)) {
      result.add(_coordInstalacion);
    }
  }
  if (needsEvidence) result.addAll(kildeEvidenceQuestions);
  return result;
}

/// Junta en `evidencias` los archivos que se subieron en las preguntas de
/// evidencia antiguas, para no perderlos al pasar al espacio libre.
List<String> mergedEvidenceUrls(Map<String, Object?> answers) {
  final urls = <String>[];
  for (final key in [kildeEvidenceQuestions.first.id, ...legacyEvidenceIds]) {
    for (final url in fileAnswerUrls(answers[key])) {
      if (!urls.contains(url)) urls.add(url);
    }
  }
  return urls;
}
