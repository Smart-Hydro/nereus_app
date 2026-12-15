import 'package:flutter/foundation.dart';
import 'package:nereus_app/core/json_util.dart';

/// Límite del API para el PDF de Nubox.
const nuboxMaxBytes = 10 * 1024 * 1024;

/// PDF elegido por el usuario, antes de subirlo.
@immutable
class NuboxPdf {
  const NuboxPdf({required this.name, required this.bytes});

  final String name;
  final List<int> bytes;
}

/// Revisa nombre y tamaño antes de llamar al API. Devuelve el mensaje de
/// error para el usuario, o null si el archivo sirve.
String? nuboxPdfProblem(NuboxPdf file) {
  if (!file.name.toLowerCase().endsWith('.pdf')) {
    return 'El archivo tiene que ser un PDF.';
  }
  if (file.bytes.isEmpty) return 'El PDF está vacío.';
  if (file.bytes.length > nuboxMaxBytes) {
    return 'El PDF pesa más de 10 MB.';
  }
  return null;
}

/// Línea de la cotización de Nubox. Los montos viajan como string decimal.
@immutable
class NuboxLine {
  const NuboxLine({
    this.position = 0,
    this.title = '',
    this.code,
    this.description = '',
    this.quantity = '1',
    this.unit = '',
    this.unitPrice = '0',
    this.discountAmount = '0',
    this.discountPercent = '0',
    this.taxIndicator = 'AF',
    this.isExempt = false,
    this.total = '0',
  });

  final int position;
  final String title;
  final String? code;
  final String description;
  final String quantity;
  final String unit;
  final String unitPrice;
  final String discountAmount;
  final String discountPercent;
  final String taxIndicator;
  final bool isExempt;
  final String total;

  factory NuboxLine.fromJson(Map<String, dynamic> json) {
    final exempt = json['is_exempt'] == true;
    return NuboxLine(
      position: asInt(json['position']),
      title: asString(json['title']),
      code: asStringOrNull(json['code']),
      description: asString(json['description']),
      quantity: asString(json['quantity'], fallback: '1'),
      unit: asString(json['unit']),
      unitPrice: asString(json['unit_price'], fallback: '0'),
      discountAmount: asString(json['discount_amount'], fallback: '0'),
      discountPercent: asString(json['discount_percent'], fallback: '0'),
      taxIndicator: asString(
        json['tax_indicator'],
        fallback: exempt ? 'EX' : 'AF',
      ),
      isExempt: exempt,
      total: asString(json['total'], fallback: '0'),
    );
  }

  NuboxLine copyWith({
    String? title,
    String? code,
    String? description,
    String? quantity,
    String? unit,
    String? unitPrice,
    String? discountAmount,
    String? discountPercent,
    bool? isExempt,
    String? total,
  }) {
    final exempt = isExempt ?? this.isExempt;
    return NuboxLine(
      position: position,
      title: title ?? this.title,
      code: code ?? this.code,
      description: description ?? this.description,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      unitPrice: unitPrice ?? this.unitPrice,
      discountAmount: discountAmount ?? this.discountAmount,
      discountPercent: discountPercent ?? this.discountPercent,
      taxIndicator: exempt ? 'EX' : 'AF',
      isExempt: exempt,
      total: total ?? this.total,
    );
  }

  Map<String, dynamic> toPayload() => {
    'title': title,
    'code': (code ?? '').trim().isEmpty ? null : code!.trim(),
    'description': description,
    'quantity': quantity,
    'unit': unit,
    'unit_price': unitPrice,
    'discount_amount': discountAmount,
    'discount_percent': discountPercent,
    'is_exempt': isExempt,
    'tax_indicator': isExempt ? 'EX' : 'AF',
  };
}

/// Datos que extrajo el parser del PDF.
@immutable
class NuboxParsed {
  const NuboxParsed({
    this.nuboxNumber = '',
    this.clientName = '',
    this.clientRut = '',
    this.issueDate = '',
    this.validUntil = '',
    this.address = '',
    this.commune = '',
    this.observations = '',
    this.netAmount = '0',
    this.exemptAmount = '0',
    this.taxAmount = '0',
    this.taxRate = '19',
    this.totalAmount = '0',
    this.lines = const [],
  });

  final String nuboxNumber;
  final String clientName;
  final String clientRut;
  final String issueDate;
  final String validUntil;
  final String address;
  final String commune;
  final String observations;
  final String netAmount;
  final String exemptAmount;
  final String taxAmount;
  final String taxRate;
  final String totalAmount;
  final List<NuboxLine> lines;

  factory NuboxParsed.fromJson(Map<String, dynamic> json) {
    final raw = json['lines'];
    return NuboxParsed(
      nuboxNumber: asString(json['nubox_number']),
      clientName: asString(json['client_name']),
      clientRut: asString(json['client_rut']),
      issueDate: asString(json['issue_date']),
      validUntil: asString(json['valid_until']),
      address: asString(json['address']),
      commune: asString(json['commune']),
      observations: asString(json['observations']),
      netAmount: asString(json['net_amount'], fallback: '0'),
      exemptAmount: asString(json['exempt_amount'], fallback: '0'),
      taxAmount: asString(json['tax_amount'], fallback: '0'),
      taxRate: asString(json['tax_rate'], fallback: '19'),
      totalAmount: asString(json['total_amount'], fallback: '0'),
      lines: [
        if (raw is List)
          for (final item in raw)
            if (item is Map)
              NuboxLine.fromJson(Map<String, dynamic>.from(item)),
      ],
    );
  }
}

@immutable
class NuboxClientSuggestion {
  const NuboxClientSuggestion({
    required this.clientId,
    this.name = '',
    this.rut = '',
    this.commercialStatus = '',
  });

  final String clientId;
  final String name;
  final String rut;
  final String commercialStatus;

  bool get isProspect => commercialStatus == 'PROSPECT';

  static NuboxClientSuggestion? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = asStringOrNull(raw['client_id']);
    if (raw['match'] == null || id == null || id.isEmpty) return null;
    return NuboxClientSuggestion(
      clientId: id,
      name: asString(raw['name']),
      rut: asString(raw['rut']),
      commercialStatus: asString(raw['commercial_status']),
    );
  }
}

@immutable
class NuboxWarning {
  const NuboxWarning({required this.code, this.field, this.message = ''});

  final String code;
  final String? field;
  final String message;

  factory NuboxWarning.fromJson(Map<String, dynamic> json) => NuboxWarning(
    code: asString(json['code']),
    field: asStringOrNull(json['field']),
    message: asString(json['message']),
  );
}

/// Respuesta de `import-nubox/preview/`. No guarda nada en el API.
@immutable
class NuboxPreview {
  const NuboxPreview({
    required this.parsed,
    this.suggestion,
    this.warnings = const [],
    this.duplicateOf,
  });

  final NuboxParsed parsed;
  final NuboxClientSuggestion? suggestion;
  final List<NuboxWarning> warnings;
  final String? duplicateOf;

  factory NuboxPreview.fromJson(Map<String, dynamic> json) {
    final parsed = json['parsed'];
    final warnings = json['warnings'];
    final duplicate = asStringOrNull(json['duplicate_of']);
    return NuboxPreview(
      parsed: NuboxParsed.fromJson(
        parsed is Map ? Map<String, dynamic>.from(parsed) : const {},
      ),
      suggestion: NuboxClientSuggestion.fromJson(json['client_suggestion']),
      warnings: [
        if (warnings is List)
          for (final item in warnings)
            if (item is Map)
              NuboxWarning.fromJson(Map<String, dynamic>.from(item)),
      ],
      duplicateOf: (duplicate ?? '').isEmpty ? null : duplicate,
    );
  }
}

/// Datos revisados que se mandan en `payload` al crear la cotización.
@immutable
class NuboxImportDraft {
  const NuboxImportDraft({
    this.opportunityId,
    this.clientId,
    this.nuboxNumber = '',
    this.issueDate = '',
    this.validUntil = '',
    this.observations = '',
    this.address = '',
    this.lines = const [],
    this.netAmount = '',
    this.exemptAmount = '',
    this.taxAmount = '',
    this.totalAmount = '',
  });

  final String? opportunityId;
  final String? clientId;
  final String nuboxNumber;
  final String issueDate;
  final String validUntil;
  final String observations;
  final String address;
  final List<NuboxLine> lines;
  final String netAmount;
  final String exemptAmount;
  final String taxAmount;
  final String totalAmount;

  /// Los totales vacíos no se mandan: el API los calcula desde las líneas.
  Map<String, dynamic> toPayload() {
    final client = int.tryParse(clientId ?? '') ?? clientId;
    return {
      if ((opportunityId ?? '').isNotEmpty) 'opportunity_id': opportunityId,
      if ((clientId ?? '').isNotEmpty) 'client_id': client,
      'nubox_number': nuboxNumber,
      if (issueDate.isNotEmpty) 'issue_date': issueDate,
      if (validUntil.isNotEmpty) 'valid_until': validUntil,
      'observations': observations,
      'address': address,
      'lines': [for (final line in lines) line.toPayload()],
      if (netAmount.isNotEmpty) 'net_amount': netAmount,
      if (exemptAmount.isNotEmpty) 'exempt_amount': exemptAmount,
      if (taxAmount.isNotEmpty) 'tax_amount': taxAmount,
      if (totalAmount.isNotEmpty) 'total_amount': totalAmount,
    };
  }
}

final _thousands = RegExp(r'^-?\d{1,3}(\.\d{3})+$');

/// Deja un número como string decimal para el API: "1.162.544" → "1162544",
/// "12,5" → "12.5" y "20.00" queda igual. Vacío si no es un número.
String nuboxAmount(String raw) {
  var text = raw.trim().replaceAll(r'$', '').replaceAll(' ', '');
  if (text.isEmpty) return '';
  if (text.contains(',')) {
    text = text.replaceAll('.', '').replaceAll(',', '.');
  } else if (_thousands.hasMatch(text)) {
    text = text.replaceAll('.', '');
  }
  return double.tryParse(text) == null ? '' : text;
}
