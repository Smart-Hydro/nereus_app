import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/presentation/kpi_widgets.dart';
import 'package:nereus_app/features/google/google_calendar.dart';
import 'package:nereus_app/features/google/google_connect.dart';
import 'package:nereus_app/features/google/google_repository.dart';

/// Filtro por calendarios sobre la agenda: "Nereus" (lo del CRM) y cada
/// calendario de Google, cada uno con su color. Falla en silencio si Google no
/// está conectado: la agenda de Nereus sigue funcionando.
class GoogleCalendarBar extends ConsumerWidget {
  const GoogleCalendarBar({
    super.key,
    required this.showApp,
    required this.onToggleApp,
  });

  final bool showApp;
  final VoidCallback onToggleApp;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(googleCalendarsProvider);
    final value = state.value;
    final prospect = value?.prospectCalendarId ?? '';
    final selectedText = Theme.of(context).colorScheme.onPrimary;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilterChip(
          key: const ValueKey('calendar-filter-app'),
          avatar: const Icon(Icons.water_drop_outlined, size: 16),
          label: Text(
            'Nereus',
            style: TextStyle(color: showApp ? selectedText : null),
          ),
          checkmarkColor: selectedText,
          selected: showApp,
          onSelected: (_) => onToggleApp(),
        ),
        if (value != null)
          for (final c in value.calendars)
            FilterChip(
              key: ValueKey('calendar-filter-${c.id}'),
              avatar: CircleAvatar(radius: 6, backgroundColor: c.color),
              label: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: (MediaQuery.sizeOf(context).width - 110).clamp(
                    80.0,
                    240.0,
                  ),
                ),
                child: Tooltip(
                  message: c.id == prospect ? '${c.name} · prospectos' : c.name,
                  child: Text(
                    c.id == prospect ? '${c.name} · prospectos' : c.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: value.visibleIds.contains(c.id)
                          ? selectedText
                          : null,
                    ),
                  ),
                ),
              ),
              checkmarkColor: selectedText,
              selected: value.visibleIds.contains(c.id),
              onSelected: (on) => _toggle(context, ref, value, c.id, on),
            ),
        if (state.isLoading && value == null)
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ActionChip(
          key: const ValueKey('calendar-settings'),
          avatar: const Icon(Icons.tune_rounded, size: 16),
          label: Text(
            value == null && !state.isLoading
                ? 'Conectar calendarios'
                : 'Calendarios',
          ),
          onPressed: () => showGoogleCalendarSettings(context, ref),
        ),
      ],
    );
  }

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    GoogleCalendarState state,
    String id,
    bool on,
  ) async {
    final next = [
      for (final v in state.visibleIds)
        if (v != id) v,
      if (on) id,
    ];
    try {
      await ref
          .read(googleRepositoryProvider)
          .saveCalendarSettings(visibleIds: next);
      ref.invalidate(googleCalendarsProvider);
    } on Object catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(userFacingErrorMessage(error))));
    }
  }
}

/// Elegir el calendario de prospectos o crear uno propio de Nereus.
Future<void> showGoogleCalendarSettings(BuildContext context, WidgetRef ref) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _CalendarSettingsDialog(),
  );
}

class _CalendarSettingsDialog extends ConsumerStatefulWidget {
  const _CalendarSettingsDialog();

  @override
  ConsumerState<_CalendarSettingsDialog> createState() =>
      _CalendarSettingsDialogState();
}

class _CalendarSettingsDialogState
    extends ConsumerState<_CalendarSettingsDialog> {
  var _busy = false;
  String? _error;

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      ref.invalidate(googleCalendarsProvider);
    } on Object catch (error) {
      if (mounted) setState(() => _error = userFacingErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(googleCalendarsProvider);
    final value = state.value;
    final muted = inkOf(context);
    return AlertDialog(
      title: const Text('Calendarios de Google'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Las reuniones con prospectos se agendan en un calendario '
                'propio para que puedas filtrarlas y no se mezclen con el resto.',
                style: TextStyle(fontSize: 13, color: muted),
              ),
              const SizedBox(height: 14),
              if (value == null && state.isLoading)
                const Center(child: CircularProgressIndicator())
              else if (value == null)
                _NotConnected(
                  message: userFacingErrorMessage(state.error ?? 'Error'),
                  onConnect: () => startGoogleConnect(ref),
                )
              else ...[
                DropdownButtonFormField<String>(
                  key: const ValueKey('prospect-calendar'),
                  initialValue:
                      value.writable.any(
                        (c) => c.id == value.prospectCalendarId,
                      )
                      ? value.prospectCalendarId
                      : '',
                  decoration: const InputDecoration(
                    labelText: 'Calendario de prospectos',
                    helperText: 'Dónde se crean las reuniones desde Nereus.',
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('Mi calendario principal'),
                    ),
                    for (final c in value.writable)
                      DropdownMenuItem(value: c.id, child: Text(c.name)),
                  ],
                  onChanged: _busy
                      ? null
                      : (id) => _run(
                          () async => ref
                              .read(googleRepositoryProvider)
                              .saveCalendarSettings(prospectCalendarId: id),
                        ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const ValueKey('create-nereus-calendar'),
                  onPressed: _busy
                      ? null
                      : () => _run(
                          () async => ref
                              .read(googleRepositoryProvider)
                              .createCalendar(),
                        ),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Crear calendario «Nereus · Prospectos»'),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: TextStyle(
                    color: NereusTokens.readable(context, NereusTokens.danger),
                    fontSize: 13,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Listo'),
        ),
      ],
    );
  }
}

class _NotConnected extends StatelessWidget {
  const _NotConnected({required this.message, required this.onConnect});

  final String message;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(message),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: onConnect,
          icon: const Icon(Icons.link_rounded),
          label: const Text('Conectar Google'),
        ),
      ],
    );
  }
}
