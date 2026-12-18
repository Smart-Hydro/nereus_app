import 'package:flutter/foundation.dart';
import 'package:nereus_app/core/json_util.dart';

/// Nota de un prospecto (`/api/crm/leads/{id}/notes/`).
@immutable
class LeadNoteItem {
  const LeadNoteItem({
    required this.id,
    required this.body,
    this.pinned = false,
    this.authorId,
    this.authorName = '',
    this.created,
  });

  factory LeadNoteItem.fromJson(Map<String, dynamic> json) => LeadNoteItem(
    id: asString(json['id']),
    body: asString(json['body']),
    pinned: json['pinned'] == true,
    authorId: asIntOrNull(json['author']),
    authorName: asString(json['author_name']),
    created: asDateTime(json['created']),
  );

  final String id;
  final String body;
  final bool pinned;
  final int? authorId;
  final String authorName;
  final DateTime? created;
}

/// Archivo adjunto. Solo se descarga por la ruta autenticada del API.
@immutable
class LeadFileItem {
  const LeadFileItem({
    required this.id,
    required this.leadId,
    required this.name,
    this.leadName = '',
    this.parent = 'lead',
    this.description = '',
    this.tags = const [],
    this.originalFilename = '',
    this.contentType = '',
    this.sizeBytes = 0,
    this.uploadedById,
    this.uploadedByName = '',
    this.downloadPath = '',
    this.created,
  });

  factory LeadFileItem.fromJson(Map<String, dynamic> json) {
    final tags = json['tags'];
    return LeadFileItem(
      id: asString(json['id']),
      leadId: asString(json['lead_id']),
      name: asString(json['name']),
      leadName: asString(json['lead_name']),
      parent: asString(json['parent'], fallback: 'lead'),
      description: asString(json['description']),
      tags: [
        if (tags is List)
          for (final tag in tags) '$tag',
      ],
      originalFilename: asString(json['original_filename']),
      contentType: asString(json['content_type']),
      sizeBytes: asInt(json['size_bytes']),
      uploadedById: asIntOrNull(json['uploaded_by']),
      uploadedByName: asString(json['uploaded_by_name']),
      downloadPath: asString(json['download_path']),
      created: asDateTime(json['created']),
    );
  }

  final String id;
  final String leadId;
  final String name;
  final String leadName;

  /// `lead`, `requirement` o `note`.
  final String parent;
  final String description;
  final List<String> tags;
  final String originalFilename;
  final String contentType;
  final int sizeBytes;
  final int? uploadedById;
  final String uploadedByName;
  final String downloadPath;
  final DateTime? created;
}

typedef LeadFilePage = ({List<LeadFileItem> items, bool hasMore});

typedef LeadTagCount = ({String tag, int count});

/// Dónde cuelga un archivo: el prospecto, un requerimiento o una nota.
typedef LeadFileParent = ({
  String leadId,
  String? requirementId,
  String? noteId,
});

/// Prospectos por región. `code` nulo = sin región.
@immutable
class RegionSummary {
  const RegionSummary({
    required this.code,
    required this.name,
    this.prospects = 0,
    this.withRequirement = 0,
    this.withOpportunity = 0,
    this.won = 0,
  });

  factory RegionSummary.fromJson(Map<String, dynamic> json) => RegionSummary(
    code: asStringOrNull(json['code']),
    name: asString(json['name']),
    prospects: asInt(json['prospects']),
    withRequirement: asInt(json['with_requirement']),
    withOpportunity: asInt(json['with_opportunity']),
    won: asInt(json['won']),
  );

  final String? code;
  final String name;
  final int prospects;
  final int withRequirement;
  final int withOpportunity;
  final int won;
}

const leadFileMaxBytes = 10 * 1024 * 1024;

const leadFileExtensions = [
  'pdf', 'png', 'jpg', 'jpeg', 'webp', //
  'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx',
];

/// Motivo por el que el API rechazaría el archivo, o `null` si se puede subir.
String? leadFileProblem(String filename, int bytes) {
  final dot = filename.lastIndexOf('.');
  final ext = dot < 0 ? '' : filename.substring(dot + 1).toLowerCase();
  if (!leadFileExtensions.contains(ext)) {
    return 'Tipo de archivo no permitido. Usa PDF, imagen o documento Office.';
  }
  if (bytes == 0) return 'El archivo está vacío.';
  if (bytes > leadFileMaxBytes) return 'El archivo supera los 10 MB.';
  return null;
}

String leadFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',')} MB';
}
