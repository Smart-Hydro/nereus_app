import 'package:flutter/material.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/lead_calendar.dart';
import 'package:nereus_app/features/crm/presentation/calendar/calendar_helpers.dart';
import 'package:nereus_app/features/crm/presentation/kpi_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

/// Fila de un evento: franja de color, hora, título y detalle. Tocarla abre la
/// ficha del prospecto o, si es de Google, el evento en Google Calendar.
class CalendarEventTile extends StatelessWidget {
  const CalendarEventTile({
    super.key,
    required this.event,
    required this.onOpenLead,
    this.showTime = true,
  });

  final LeadCalendarEvent event;
  final ValueChanged<String> onOpenLead;
  final bool showTime;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    final tone = calendarEventTone(event);
    final overdue = event.isOverdue && !event.done;
    final time = event.datetime == null
        ? ''
        : NereusFormat.time(event.datetime);
    final who = [
      if ((event.leadName ?? '').isNotEmpty) event.leadName!,
      if ((event.assignedToName ?? '').isNotEmpty) event.assignedToName!,
    ].join(' · ');
    final googleName = (event.calendarName ?? '').isEmpty
        ? 'Google Calendar'
        : event.calendarName!;
    final detail = [
      if (showTime && time.isNotEmpty) time,
      if (event.type == 'google') googleName else calendarTypeLabel(event.type),
      if (overdue) 'vencido',
      if (who.isNotEmpty) who,
    ].join(' · ');
    final leadId = event.leadId;
    final url = event.url ?? '';
    final tappable = leadId != null || url.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: tone.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(NereusTokens.radiusMd),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: !tappable
              ? null
              : leadId != null
              ? () => onOpenLead(leadId)
              : () => launchUrl(Uri.parse(url)),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 4, color: tone),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          event.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            decoration: event.done
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        if (detail.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            detail,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: overdue
                                  ? NereusTokens.readable(
                                      context,
                                      NereusTokens.danger,
                                    )
                                  : muted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (url.isNotEmpty && leadId == null)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Icon(
                      Icons.open_in_new_rounded,
                      size: 16,
                      color: muted,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
