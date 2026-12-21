import 'package:flutter/foundation.dart';
import 'package:nereus_app/core/json_util.dart';

/// Evento de `GET /api/crm/leads/calendar/` (contrato real).
@immutable
class LeadCalendarEvent {
  const LeadCalendarEvent({
    required this.id,
    required this.type,
    required this.title,
    this.date,
    this.datetime,
    this.leadId,
    this.leadName,
    this.assignedToName,
    this.done = false,
    this.priority = 'NORMAL',
    this.isOverdue = false,
    this.calendarName,
    this.colorHex,
    this.url,
  });

  final String id;

  /// contact | requirement | activity | survey | google (otro calendario)
  final String type;
  final String title;
  final DateTime? date;
  final DateTime? datetime;
  final String? leadId;
  final String? leadName;
  final String? assignedToName;
  final bool done;
  final String priority;
  final bool isOverdue;

  /// Solo eventos `google`: calendario de origen, su color y el enlace.
  final String? calendarName;
  final String? colorHex;
  final String? url;

  factory LeadCalendarEvent.fromJson(Map<String, dynamic> json) {
    return LeadCalendarEvent(
      id: asString(json['id']),
      type: asString(json['type'], fallback: 'activity'),
      title: asString(json['title'], fallback: 'Evento'),
      date: DateTime.tryParse(asString(json['date'])),
      datetime: DateTime.tryParse(asString(json['datetime'])),
      leadId: asStringOrNull(json['lead_id']),
      leadName: asStringOrNull(json['lead_name']),
      assignedToName: asStringOrNull(json['assigned_to_name']),
      done: json['done'] == true,
      priority: asString(json['priority'], fallback: 'NORMAL'),
      isOverdue: json['is_overdue'] == true,
    );
  }
}
