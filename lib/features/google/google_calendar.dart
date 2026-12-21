import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/json_util.dart';
import 'package:nereus_app/features/google/google_repository.dart';

/// Un calendario de la cuenta de Google del usuario.
@immutable
class GoogleCalendarInfo {
  const GoogleCalendarInfo({
    required this.id,
    required this.name,
    this.colorHex = '',
    this.primary = false,
    this.canWrite = true,
  });

  factory GoogleCalendarInfo.fromJson(Map<String, dynamic> json) =>
      GoogleCalendarInfo(
        id: asString(json['id']),
        name: asString(json['name'], fallback: 'Calendario'),
        colorHex: asString(json['color']),
        primary: json['primary'] == true,
        canWrite: json['can_write'] != false,
      );

  final String id;
  final String name;
  final String colorHex;
  final bool primary;
  final bool canWrite;

  Color get color => parseCalendarColor(colorHex);
}

/// `#rrggbb` de Google a [Color]; gris si no viene.
Color parseCalendarColor(String hex) {
  final clean = hex.replaceFirst('#', '');
  if (clean.length != 6) return const Color(0xFF64748B);
  final value = int.tryParse(clean, radix: 16);
  return value == null ? const Color(0xFF64748B) : Color(0xFF000000 | value);
}

/// Calendarios del usuario, el elegido para prospectos y los visibles.
@immutable
class GoogleCalendarState {
  const GoogleCalendarState({
    this.calendars = const [],
    this.prospectCalendarId = '',
    this.visibleIds = const [],
  });

  factory GoogleCalendarState.fromJson(Map<String, dynamic> json) {
    List<String> ids(Object? raw) => [
      if (raw is List)
        for (final v in raw) '$v',
    ];
    return GoogleCalendarState(
      calendars: [
        for (final row in (json['calendars'] as List?) ?? const [])
          if (row is Map)
            GoogleCalendarInfo.fromJson(Map<String, dynamic>.from(row)),
      ],
      prospectCalendarId: asString(json['prospect_calendar_id']),
      visibleIds: ids(json['visible_calendar_ids']),
    );
  }

  final List<GoogleCalendarInfo> calendars;
  final String prospectCalendarId;
  final List<String> visibleIds;

  GoogleCalendarInfo? get prospectCalendar {
    for (final c in calendars) {
      if (c.id == prospectCalendarId) return c;
    }
    return null;
  }

  List<GoogleCalendarInfo> get writable => [
    for (final c in calendars)
      if (c.canWrite) c,
  ];
}

/// Evento de un calendario de Google (no es del CRM).
@immutable
class GoogleCalendarEvent {
  const GoogleCalendarEvent({
    required this.id,
    required this.calendarId,
    required this.calendarName,
    required this.title,
    required this.start,
    this.allDay = false,
    this.colorHex = '',
    this.htmlLink = '',
  });

  factory GoogleCalendarEvent.fromJson(Map<String, dynamic> json) =>
      GoogleCalendarEvent(
        id: asString(json['id']),
        calendarId: asString(json['calendar_id']),
        calendarName: asString(json['calendar_name']),
        title: asString(json['title'], fallback: 'Sin título'),
        start: DateTime.tryParse(asString(json['start']))?.toLocal(),
        allDay: json['all_day'] == true,
        colorHex: asString(json['color']),
        htmlLink: asString(json['html_link']),
      );

  final String id;
  final String calendarId;
  final String calendarName;
  final String title;
  final DateTime? start;
  final bool allDay;
  final String colorHex;
  final String htmlLink;
}

typedef GoogleEventsQuery = ({String from, String to, String ids});

final googleCalendarsProvider = FutureProvider.autoDispose<GoogleCalendarState>(
  (ref) => ref.watch(googleRepositoryProvider).calendars(),
);

/// Eventos de Google de los calendarios indicados (`ids` separados por coma).
final googleCalendarEventsProvider = FutureProvider.autoDispose
    .family<List<GoogleCalendarEvent>, GoogleEventsQuery>(
      (ref, query) => ref
          .watch(googleRepositoryProvider)
          .calendarEvents(from: query.from, to: query.to, ids: query.ids),
    );
