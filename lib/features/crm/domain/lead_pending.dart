import 'package:flutter/foundation.dart';
import 'package:nereus_app/core/json_util.dart';
import 'package:nereus_app/features/crm/domain/lead_priority.dart';

/// Fila de GET /api/crm/leads/my_pending/.
@immutable
class LeadPendingItem {
  const LeadPendingItem({
    required this.id,
    required this.name,
    this.company,
    this.priority = 'NORMAL',
    this.requirementText,
    this.requirementDueDate,
    this.isOverdue = false,
    this.requirementAssignedToName,
    this.lastContactAt,
  });

  final String id;
  final String name;
  final String? company;
  final String priority;
  final String? requirementText;
  final DateTime? requirementDueDate;
  final bool isOverdue;
  final String? requirementAssignedToName;
  final DateTime? lastContactAt;

  LeadPriority get priorityLevel => LeadPriority.of(priority);

  /// Mismos campos que la lista de prospectos: nombre completo o partes.
  static String _nameOf(Map<String, dynamic> json) {
    final full = asString(json['full_name']).trim();
    if (full.isNotEmpty) return full;
    final parts =
        '${asString(json['first_name'])} ${asString(json['last_name'])}'.trim();
    if (parts.isNotEmpty) return parts;
    return asStringOrNull(json['company']) ?? 'Prospecto';
  }

  factory LeadPendingItem.fromJson(Map<String, dynamic> json) {
    return LeadPendingItem(
      id: asString(json['id']),
      name: _nameOf(json),
      company: asStringOrNull(json['company']),
      priority: LeadPriority.normalize(asStringOrNull(json['priority'])),
      requirementText: asStringOrNull(json['requirement_text']),
      requirementDueDate: DateTime.tryParse(
        asString(json['requirement_due_date']),
      ),
      isOverdue: json['is_overdue'] == true,
      requirementAssignedToName: asStringOrNull(
        json['requirement_assigned_to_name'],
      ),
      lastContactAt: DateTime.tryParse(asString(json['last_contact_at'])),
    );
  }
}
