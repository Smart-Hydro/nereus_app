import 'package:flutter/foundation.dart';

/// Prioridad del prospecto, de mayor a menor urgencia.
@immutable
class LeadPriority {
  const LeadPriority(this.code, this.label);

  final String code;
  final String label;

  static const urgent = LeadPriority('URGENT', 'Urgente');
  static const high = LeadPriority('HIGH', 'Alta');
  static const normal = LeadPriority('NORMAL', 'Normal');
  static const low = LeadPriority('LOW', 'Baja');

  static const all = [urgent, high, normal, low];

  /// Código válido o `NORMAL` si el API no lo trae o es desconocido.
  static String normalize(String? code) {
    final upper = code?.trim().toUpperCase() ?? '';
    return all.any((p) => p.code == upper) ? upper : normal.code;
  }

  static LeadPriority of(String? code) {
    final normalized = normalize(code);
    return all.firstWhere((p) => p.code == normalized);
  }

  @override
  bool operator ==(Object other) => other is LeadPriority && other.code == code;

  @override
  int get hashCode => code.hashCode;
}
