import 'package:flutter/foundation.dart';
import 'package:nereus_app/core/json_util.dart';

/// Resultado de una fila del archivo de importación.
@immutable
class LeadImportRow {
  const LeadImportRow({
    required this.row,
    required this.name,
    required this.status,
    this.message = '',
    this.warnings = const [],
  });

  factory LeadImportRow.fromJson(Map<String, dynamic> json) => LeadImportRow(
    row: asIntOrNull(json['row']) ?? 0,
    name: asString(json['name']),
    status: asString(json['status']),
    message: asString(json['message']),
    warnings: [
      for (final w in (json['warnings'] as List<dynamic>? ?? const []))
        w.toString(),
    ],
  );

  final int row;
  final String name;

  /// `ok`, `duplicate` o `error`.
  final String status;
  final String message;
  final List<String> warnings;

  bool get isOk => status == 'ok';
  bool get isDuplicate => status == 'duplicate';
  bool get isError => status == 'error';
}

/// Informe de la API: vista previa (`dry_run`) o resultado de la importación.
@immutable
class LeadImportReport {
  const LeadImportReport({
    required this.dryRun,
    required this.total,
    required this.valid,
    required this.duplicates,
    required this.errors,
    required this.rows,
  });

  factory LeadImportReport.fromJson(Map<String, dynamic> json) {
    final dry = json['dry_run'] != false;
    return LeadImportReport(
      dryRun: dry,
      total: asIntOrNull(json['total']) ?? 0,
      valid: asIntOrNull(json[dry ? 'to_create' : 'created']) ?? 0,
      duplicates: asIntOrNull(json['duplicates']) ?? 0,
      errors: asIntOrNull(json['errors']) ?? 0,
      rows: [
        for (final r in (json['rows'] as List<dynamic>? ?? const []))
          LeadImportRow.fromJson(r as Map<String, dynamic>),
      ],
    );
  }

  final bool dryRun;
  final int total;

  /// Prospectos que se crearán (vista previa) o que se crearon.
  final int valid;
  final int duplicates;
  final int errors;
  final List<LeadImportRow> rows;
}
