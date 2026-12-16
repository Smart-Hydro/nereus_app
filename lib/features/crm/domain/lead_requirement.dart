import 'package:flutter/foundation.dart';
import 'package:nereus_app/core/json_util.dart';

/// Un contacto del historial (`GET /api/crm/leads/{id}/requirements/`).
@immutable
class LeadRequirementItem {
  const LeadRequirementItem({
    required this.id,
    required this.outcome,
    this.outcomeDisplay = '',
    this.channel = '',
    this.channelDisplay = '',
    this.text = '',
    this.reason = '',
    this.dueDate,
    this.assignedToName = '',
    this.createdByName = '',
    this.created,
    this.status = 'open',
    this.closeResult = '',
    this.closeReason = '',
    this.closedAt,
    this.closedByName = '',
  });

  factory LeadRequirementItem.fromJson(Map<String, dynamic> json) {
    return LeadRequirementItem(
      id: asString(json['id']),
      outcome: asString(json['outcome']),
      outcomeDisplay: asString(json['outcome_display']),
      channel: asString(json['channel']),
      channelDisplay: asString(json['channel_display']),
      text: asString(json['text']),
      reason: asString(json['reason']),
      dueDate: DateTime.tryParse(asString(json['due_date'])),
      assignedToName: asString(json['assigned_to_name']),
      createdByName: asString(json['created_by_name']),
      created: asDateTime(json['created']),
      status: asString(json['status'], fallback: 'open'),
      closeResult: asString(json['close_result']),
      closeReason: asString(json['close_reason']),
      closedAt: asDateTime(json['closed_at']),
      closedByName: asString(json['closed_by_name']),
    );
  }

  final String id;
  final String outcome;
  final String outcomeDisplay;
  final String channel;
  final String channelDisplay;
  final String text;
  final String reason;
  final DateTime? dueDate;
  final String assignedToName;
  final String createdByName;
  final DateTime? created;

  /// `open` o `closed`.
  final String status;

  /// `procede` o `no_procede` cuando está cerrado.
  final String closeResult;
  final String closeReason;
  final DateTime? closedAt;
  final String closedByName;

  bool get isClosed => status == 'closed';

  /// Copia abierta (`result` vacío) o cerrada con ese resultado.
  LeadRequirementItem withClose({
    String result = '',
    String reason = '',
    DateTime? at,
    String by = '',
  }) => LeadRequirementItem(
    id: id,
    outcome: outcome,
    outcomeDisplay: outcomeDisplay,
    channel: channel,
    channelDisplay: channelDisplay,
    text: text,
    reason: this.reason,
    dueDate: dueDate,
    assignedToName: assignedToName,
    createdByName: createdByName,
    created: created,
    status: result.isEmpty ? 'open' : 'closed',
    closeResult: result,
    closeReason: reason,
    closedAt: at,
    closedByName: by,
  );
}

typedef LeadRequirementPage = ({
  List<LeadRequirementItem> items,
  bool hasMore,
});
