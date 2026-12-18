import 'package:nereus_app/core/json_util.dart';

class FichaSection {
  const FichaSection({
    required this.id,
    required this.name,
    required this.key,
    this.description,
    this.color,
    this.icon,
    this.displayOrder = 0,
  });

  final String id;
  final String name;
  final String key;
  final String? description;
  final String? color;
  final String? icon;
  final int displayOrder;

  bool get isTenencias => key == 'derechos_agua';
  bool get isCaptacion => key == 'captacion';

  factory FichaSection.fromJson(Map<String, dynamic> json) {
    return FichaSection(
      id: asString(json['id']),
      name: asString(json['name']),
      key: asString(json['key']),
      description: asStringOrNull(json['description']),
      color: asStringOrNull(json['color']),
      icon: asStringOrNull(json['icon']),
      displayOrder: asInt(json['display_order']),
    );
  }
}

class FichaField {
  const FichaField({
    required this.id,
    required this.name,
    required this.key,
    this.fieldType = 'TEXT',
    this.unit,
    this.options = const [],
    this.required = false,
    this.groupId,
    this.groupKey,
    this.groupName,
  });

  final String id;
  final String name;
  final String key;
  final String fieldType;
  final String? unit;
  final List<String> options;
  final bool required;
  final String? groupId;
  final String? groupKey;
  final String? groupName;

  factory FichaField.fromJson(Map<String, dynamic> json) {
    return FichaField(
      id: asString(json['id']),
      name: asString(json['name']),
      key: asString(json['key']),
      fieldType: asString(json['field_type'], fallback: 'TEXT'),
      unit: asStringOrNull(json['unit']),
      options: _parseOptions(json['options']),
      required: json['is_required'] == true,
      groupId: _refId(json['group']),
      groupKey: asStringOrNull(
        json['group_key'] ??
            (json['group'] is Map ? (json['group'] as Map)['key'] : null),
      ),
      groupName: asStringOrNull(
        json['group_name'] ??
            (json['group'] is Map ? (json['group'] as Map)['name'] : null),
      ),
    );
  }
}

String? _refId(dynamic value) {
  if (value == null) return null;
  if (value is Map) return asStringOrNull(value['id']);
  return asStringOrNull(value);
}

List<String> _parseOptions(dynamic raw) {
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      if (item is String)
        item
      else if (item is Map)
        asString(item['label'] ?? item['value']),
  ].where((value) => value.isNotEmpty).toList();
}

class FichaValue {
  const FichaValue({
    required this.id,
    required this.clientId,
    required this.fieldId,
    this.fieldKey,
    this.displayValue,
    this.raw,
  });

  final String id;
  final String clientId;
  final String fieldId;
  final String? fieldKey;
  final String? displayValue;
  final Object? raw;

  factory FichaValue.fromJson(Map<String, dynamic> json) {
    return FichaValue(
      id: asString(json['id']),
      clientId: asString(json['client']),
      fieldId: asString(json['field_definition']),
      fieldKey: asStringOrNull(json['field_key']),
      displayValue: asStringOrNull(json['display_value'] ?? json['value']),
      raw: json['value'],
    );
  }
}

class PdfFichaTemplate {
  const PdfFichaTemplate({
    required this.id,
    required this.name,
    this.isDefault = false,
  });

  final String id;
  final String name;
  final bool isDefault;

  factory PdfFichaTemplate.fromJson(Map<String, dynamic> json) {
    return PdfFichaTemplate(
      id: asString(json['id']),
      name: asString(json['name']),
      isDefault: json['is_default'] == true,
    );
  }
}

enum LevantamientoQuestionType {
  text,
  number,
  integer,
  decimal,
  boolean,
  select,
  multiselect,
  date,
  datetime,
  url,
  email,
  phone,
  file,
  image,
  // Coordenadas «lat, lng», tomadas del GPS o escritas a mano.
  location,
}

class LevantamientoQuestion {
  const LevantamientoQuestion({
    required this.id,
    required this.label,
    this.type = LevantamientoQuestionType.text,
    this.required = false,
    this.options = const [],
    this.group,
  });

  final String id;
  final String label;
  final LevantamientoQuestionType type;
  final bool required;
  final List<String> options;

  /// Título del grupo en el formulario. El API lo guarda tal cual.
  final String? group;

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'label': label,
    'required': required,
    if (options.isNotEmpty) 'options': options,
    if (group != null) 'group': group,
  };

  factory LevantamientoQuestion.fromJson(Map<String, dynamic> json) {
    final rawType = asString(json['type'], fallback: 'text').toLowerCase();
    return LevantamientoQuestion(
      id: asString(json['id']),
      label: asString(json['label']),
      type: _parseQuestionType(rawType),
      required: json['required'] == true,
      options: _questionOptions(json['options']),
      group: asStringOrNull(json['group']),
    );
  }
}

List<String> _questionOptions(dynamic raw) {
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      if (item is String)
        item
      else if (item is Map)
        asString(item['label'] ?? item['value']),
  ].where((value) => value.isNotEmpty).toList();
}

LevantamientoQuestionType _parseQuestionType(String rawType) {
  return LevantamientoQuestionType.values.firstWhere(
    (value) => value.name == rawType,
    orElse: () => LevantamientoQuestionType.text,
  );
}

class LevantamientoTemplate {
  const LevantamientoTemplate({
    required this.id,
    required this.name,
    this.description,
    this.questions = const [],
  });

  final String id;
  final String name;
  final String? description;
  final List<LevantamientoQuestion> questions;

  factory LevantamientoTemplate.fromJson(Map<String, dynamic> json) {
    return LevantamientoTemplate(
      id: asString(json['id']),
      name: asString(json['name']),
      description: asStringOrNull(json['description']),
      questions: [
        for (final item in asMapList(json['questions']))
          LevantamientoQuestion.fromJson(item),
      ],
    );
  }
}

class Levantamiento {
  const Levantamiento({
    required this.id,
    required this.title,
    this.slug,
    this.status = 'DRAFT',
    this.questions = const [],
    this.businessLineId,
    this.businessLineName,
    this.clientId,
    this.clientName,
    this.plantId,
    this.plantName,
    this.isCompleted = false,
    this.completedAt,
    this.createdAt,
    this.canCreateQuotation = false,
    this.quotationId,
    this.opportunityId,
  });

  final String id;
  final String title;
  final String? slug;
  final String? businessLineId;
  final String? businessLineName;
  final String? clientId;
  final String? clientName;
  final String? plantId;
  final String? plantName;
  final bool isCompleted;
  final DateTime? completedAt;
  final DateTime? createdAt;
  final bool canCreateQuotation;
  final String? quotationId;
  final String? opportunityId;
  final String status;
  final List<LevantamientoQuestion> questions;

  bool get isActive => status == 'ACTIVE';

  /// Los levantamientos antiguos pueden no tener empresa.
  bool get isUnassigned => clientId == null;

  factory Levantamiento.fromJson(Map<String, dynamic> json) {
    return Levantamiento(
      id: asString(json['id']),
      title: asString(json['title']),
      slug: asStringOrNull(json['slug']),
      businessLineId: asStringOrNull(
        json['business_line_id'] ?? json['business_line'],
      ),
      businessLineName: asStringOrNull(json['business_line_name']),
      clientId: asStringOrNull(json['client']),
      clientName: asStringOrNull(json['client_name']),
      plantId: asStringOrNull(json['plant']),
      plantName: asStringOrNull(json['plant_name']),
      isCompleted: json['is_completed'] == true,
      completedAt: asDateTime(json['completed_at']),
      createdAt: asDateTime(json['created']),
      canCreateQuotation: json['can_create_quotation'] == true,
      quotationId: asStringOrNull(json['quotation_id']),
      opportunityId: asStringOrNull(json['opportunity_id']),
      status: asString(json['status'], fallback: 'DRAFT'),
      questions: [
        for (final item in asMapList(json['questions']))
          LevantamientoQuestion.fromJson(item),
      ],
    );
  }
}

class LevantamientoRespuesta {
  const LevantamientoRespuesta({
    required this.id,
    required this.surveyId,
    this.clientId,
    this.answers = const {},
    this.createdAt,
    this.contact,
  });

  final String id;
  final String surveyId;
  final String? clientId;
  final Map<String, Object?> answers;
  final DateTime? createdAt;

  /// Nombre de quien respondió; si falta, su correo.
  final String? contact;

  factory LevantamientoRespuesta.fromJson(Map<String, dynamic> json) {
    final raw = json['answers'];
    return LevantamientoRespuesta(
      id: asString(json['id']),
      surveyId: asString(json['survey']),
      clientId: asStringOrNull(json['client']),
      answers: raw is Map ? Map<String, Object?>.from(raw) : const {},
      createdAt: asDateTime(json['created'] ?? json['created_at']),
      contact:
          asStringOrNull(json['respondent_name']) ??
          asStringOrNull(json['respondent_email']),
    );
  }
}

class ApplyAnswersResult {
  const ApplyAnswersResult({required this.applied, required this.skipped});

  final int applied;
  final int skipped;
}

/// Evidencia subida a un levantamiento: la URL se guarda como respuesta.
class SurveyFile {
  const SurveyFile({required this.url, required this.name});

  final String url;
  final String name;

  factory SurveyFile.fromJson(Map<String, dynamic> json) => SurveyFile(
    url: asString(json['url'] ?? json['file']),
    name: asString(json['original_filename'], fallback: 'archivo'),
  );
}

/// Extensiones que se muestran como imagen.
bool isImageName(String name) {
  final clean = name.split('?').first.toLowerCase();
  return const ['.jpg', '.jpeg', '.png', '.webp', '.gif'].any(clean.endsWith);
}

/// Nombre legible de un archivo a partir de su URL.
String fileNameOfUrl(String url) =>
    Uri.decodeComponent(url.split('?').first.split('/').last)
        .replaceAll('_', ' ');

/// Nombre con el que se sube un archivo: el que escribió la persona más la
/// extensión del archivo original. Sin nombre escrito queda el original.
String evidenceUploadName(String typed, String original) {
  final clean = typed.replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ').trim();
  if (clean.isEmpty) return original;
  final dot = original.lastIndexOf('.');
  final ext = dot > 0 ? original.substring(dot).toLowerCase() : '';
  return ext.isEmpty || clean.toLowerCase().endsWith(ext)
      ? clean
      : '$clean$ext';
}

/// Nombre sugerido para un archivo recién elegido: el original sin extensión.
String evidenceSuggestedName(String original) {
  final dot = original.lastIndexOf('.');
  return dot > 0 ? original.substring(0, dot) : original;
}

/// Las respuestas de archivo guardan una URL o una lista de URLs.
List<String> fileAnswerUrls(Object? value) {
  if (value is List) {
    return [
      for (final item in value)
        if ('$item'.trim().isNotEmpty) '$item',
    ];
  }
  final text = '${value ?? ''}'.trim();
  return text.isEmpty ? const [] : [text];
}

/// Coordenadas guardadas como «lat, lng» con 6 decimales (≈ 10 cm).
String formatCoordinates(double lat, double lng) =>
    '${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}';

/// Lee «lat, lng» (con coma o espacio). Null si no es una coordenada válida.
({double lat, double lng})? parseCoordinates(String? text) {
  final parts = (text ?? '')
      .trim()
      .split(RegExp(r'[,;\s]+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.length != 2) return null;
  final lat = double.tryParse(parts[0].replaceAll(',', '.'));
  final lng = double.tryParse(parts[1].replaceAll(',', '.'));
  if (lat == null || lng == null) return null;
  if (lat < -90 || lat > 90 || lng < -180 || lng > 180) return null;
  return (lat: lat, lng: lng);
}
