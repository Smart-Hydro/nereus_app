import 'package:nereus_app/features/fichas/domain/ficha_models.dart';

/// Formulario provisional mientras llega el Excel oficial (nereus_api#172).
/// No pregunta lo que ya vive en la empresa, la planta o el contacto.
const kildeFormName = 'Levantamiento Kilde (provisional)';

const _general = '1. Datos generales';
const _puntos = '2. Puntos de agua';
const _muestras = '3. Muestras y análisis';
const _equipos = '4. Equipos existentes';
const _requerimientos = '5. Requerimientos';
const _fotos = '6. Fotos';
const _cierre = '7. Cierre';

const _numero = LevantamientoQuestionType.number;
const _fecha = LevantamientoQuestionType.date;
const _lista = LevantamientoQuestionType.select;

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

/// `pozo`, `caudal`, `profundidad`, `energia` y `conectividad` conservan su id:
/// el API los lee al derivar a Strøm.
final kildeFormQuestions = <LevantamientoQuestion>[
  _q(_general, 'folio', 'Folio'),
  _q(_general, 'fecha_levantamiento', 'Fecha', type: _fecha),
  _q(_general, 'ejecutivo', 'Ejecutivo'),
  _q(
    _puntos,
    'punto_numero',
    'Número de punto',
    type: LevantamientoQuestionType.integer,
  ),
  _q(_puntos, 'pozo', 'Nombre del punto o pozo', required: true),
  _q(
    _puntos,
    'punto_tipo',
    'Tipo de punto',
    type: _lista,
    options: const ['Pozo', 'Superficial', 'Estanque', 'Fluvial'],
  ),
  _q(_puntos, 'caudal', 'Caudal (L/s)', type: _numero, required: true),
  _q(_puntos, 'profundidad', 'Profundidad (m)', type: _numero, required: true),
  _q(_puntos, 'presion', 'Presión (bar)', type: _numero),
  _q(_puntos, 'temperatura', 'Temperatura (°C)', type: _numero),
  _q(_puntos, 'energia', 'Energía', required: true),
  _q(_puntos, 'conectividad', 'Conectividad', required: true),
  _q(_puntos, 'punto_observaciones', 'Observaciones del punto'),
  _q(_muestras, 'muestra_punto', 'Punto de la muestra'),
  _q(_muestras, 'muestra_parametro', 'Parámetro'),
  _q(_muestras, 'muestra_valor', 'Valor'),
  _q(_muestras, 'muestra_unidad', 'Unidad'),
  _q(_muestras, 'muestra_metodo', 'Método'),
  _q(_muestras, 'muestra_fecha', 'Fecha de la muestra', type: _fecha),
  _q(_equipos, 'equipo_nombre', 'Equipo'),
  _q(_equipos, 'equipo_modelo', 'Marca y modelo'),
  _q(
    _equipos,
    'equipo_anio',
    'Año',
    type: LevantamientoQuestionType.integer,
  ),
  _q(
    _equipos,
    'equipo_estado',
    'Estado',
    type: _lista,
    options: const ['Bueno', 'Regular', 'Malo'],
  ),
  _q(_equipos, 'equipo_capacidad', 'Capacidad'),
  _q(_equipos, 'equipo_mantencion', 'Mantención'),
  _q(_equipos, 'equipo_observaciones', 'Observaciones del equipo'),
  _q(_requerimientos, 'requerimiento_necesidad', 'Necesidad'),
  _q(
    _requerimientos,
    'requerimiento_prioridad',
    'Prioridad',
    type: _lista,
    options: const ['Alta', 'Media', 'Baja'],
  ),
  _q(_requerimientos, 'requerimiento_solucion', 'Solución propuesta'),
  _q(_requerimientos, 'requerimiento_puntos', 'Puntos asociados'),
  _q(_fotos, 'foto_punto', 'Punto de la foto'),
  _q(_fotos, 'foto_descripcion', 'Descripción'),
  _q(_fotos, 'fotos', 'Archivo o enlace de Drive'),
  _q(_fotos, 'foto_fecha', 'Fecha de la foto', type: _fecha),
  _q(_cierre, 'cierre_fecha', 'Fecha de cierre', type: _fecha),
  _q(_cierre, 'observaciones', 'Observaciones finales'),
  _q(_cierre, 'cierre_responsable', 'Responsable'),
];
