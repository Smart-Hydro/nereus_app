import 'package:flutter/foundation.dart';
import 'package:nereus_app/core/json_util.dart';

/// Alcance de un permiso para editar casos de otros.
enum EditGrantScope {
  /// Puede editar los casos de cualquiera.
  all('ALL'),

  /// Puede editar los casos de una persona (reemplazos).
  user('USER'),

  /// Toma un caso concreto desde una etapa hasta el cierre.
  caseScope('CASE');

  const EditGrantScope(this.code);

  final String code;

  static EditGrantScope parse(String? raw) => EditGrantScope.values.firstWhere(
    (scope) => scope.code == raw,
    orElse: () => EditGrantScope.caseScope,
  );
}

/// Permiso vigente para editar casos que no son del que lo recibe.
@immutable
class KildeEditGrant {
  const KildeEditGrant({
    required this.id,
    required this.granteeId,
    required this.granteeLabel,
    required this.scope,
    this.targetUserId,
    this.targetUserLabel,
    this.leadId,
    this.opportunityId,
    this.fromStageId,
    this.validUntil,
    this.grantedByLabel,
    this.isActive = true,
  });

  final String id;
  final String granteeId;
  final String granteeLabel;
  final EditGrantScope scope;
  final String? targetUserId;
  final String? targetUserLabel;
  final String? leadId;
  final String? opportunityId;
  final String? fromStageId;
  final String? validUntil;
  final String? grantedByLabel;
  final bool isActive;

  factory KildeEditGrant.fromJson(Map<String, dynamic> json) => KildeEditGrant(
    id: asString(json['id']),
    granteeId: asString(json['grantee_id']),
    granteeLabel: asString(json['grantee_label'], fallback: 'Persona'),
    scope: EditGrantScope.parse(asStringOrNull(json['scope'])),
    targetUserId: asStringOrNull(json['target_user_id']),
    targetUserLabel: asStringOrNull(json['target_user_label']),
    leadId: asStringOrNull(json['lead_id']),
    opportunityId: asStringOrNull(json['opportunity_id']),
    fromStageId: asStringOrNull(json['from_stage_id']),
    validUntil: asStringOrNull(json['valid_until']),
    grantedByLabel: asStringOrNull(json['granted_by_label']),
    isActive: json['is_active'] != false,
  );
}
