import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/presentation/calendar/calendar_helpers.dart';

/// Barra superior del calendario: período, navegación, «Hoy» y selector de
/// vista. En anchos pequeños el selector baja a una segunda fila.
class CalendarToolbar extends StatelessWidget {
  const CalendarToolbar({
    super.key,
    required this.scope,
    required this.label,
    required this.onScope,
    required this.onPrev,
    required this.onNext,
    required this.onToday,
  });

  final CalendarScope scope;
  final String label;
  final ValueChanged<CalendarScope> onScope;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final oneRow = box.maxWidth >= 640;
        final nav = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            OutlinedButton(
              key: const ValueKey('calendar-today'),
              onPressed: onToday,
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                minimumSize: const Size(0, 36),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(NereusTokens.radiusMd),
                ),
              ),
              child: const Text('Hoy'),
            ),
            IconButton(
              tooltip: 'Anterior',
              onPressed: onPrev,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            IconButton(
              tooltip: 'Siguiente',
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        );
        final title = Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        );
        final selector = _ScopeSelector(scope: scope, onChanged: onScope);
        if (oneRow) {
          return Row(
            children: [
              Expanded(child: title),
              const SizedBox(width: 8),
              nav,
              const SizedBox(width: 12),
              selector,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: title),
                nav,
              ],
            ),
            const SizedBox(height: 8),
            selector,
          ],
        );
      },
    );
  }
}

class _ScopeSelector extends StatelessWidget {
  const _ScopeSelector({required this.scope, required this.onChanged});

  final CalendarScope scope;
  final ValueChanged<CalendarScope> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<CalendarScope>(
      key: const ValueKey('calendar-scope'),
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        textStyle: const TextStyle(fontSize: 13),
        selectedBackgroundColor: NereusTokens.navy,
        selectedForegroundColor: Theme.of(context).colorScheme.onPrimary,
      ),
      segments: [
        for (final s in CalendarScope.values)
          ButtonSegment(
            value: s,
            label: Text(s.label, maxLines: 1, softWrap: false),
          ),
      ],
      selected: {scope},
      onSelectionChanged: (v) => onChanged(v.first),
    );
  }
}
