import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/lead_priority.dart';

IconData priorityIcon(LeadPriority priority) => switch (priority.code) {
  'URGENT' => Icons.priority_high_rounded,
  'HIGH' => Icons.keyboard_double_arrow_up_rounded,
  'LOW' => Icons.keyboard_arrow_down_rounded,
  _ => Icons.remove_rounded,
};

Color priorityTone(LeadPriority priority) => switch (priority.code) {
  'URGENT' => NereusTokens.danger,
  'HIGH' => NereusTokens.amber,
  'LOW' => NereusTokens.inkMuted.withValues(alpha: 0.7),
  _ => NereusTokens.inkMuted,
};

/// Chip de prioridad con ícono: Urgente rojo, Alta ámbar, Normal y Baja neutros.
class LeadPriorityChip extends StatelessWidget {
  const LeadPriorityChip({super.key, required this.priority});

  final String? priority;

  @override
  Widget build(BuildContext context) {
    final level = LeadPriority.of(priority);
    final tone = priorityTone(level);
    final accent = NereusTokens.readable(context, tone);
    return Semantics(
      label: 'Prioridad ${level.label}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: tone.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(priorityIcon(level), size: 13, color: accent),
            const SizedBox(width: 3),
            Text(
              level.label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Selector de prioridad (opcional: por defecto Normal).
class LeadPrioritySelector extends StatelessWidget {
  const LeadPrioritySelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    // Los cuatro niveles juntos y pegados a la izquierda, sin estirarse.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 2,
        children: [
          for (final level in LeadPriority.all)
            ChoiceChip(
              avatar: Icon(
                priorityIcon(level),
                size: 14,
                color: value == level.code
                    ? NereusTokens.readable(context, priorityTone(level))
                    : null,
              ),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(level.label),
              ),
              // Seleccionado: texto con el tono legible de la prioridad
              // (antes quedaba blanco sobre gris claro).
              labelStyle: value == level.code
                  ? TextStyle(
                      fontWeight: FontWeight.w600,
                      color: NereusTokens.readable(
                        context,
                        priorityTone(level),
                      ),
                    )
                  : null,
              selected: value == level.code,
              selectedColor: priorityTone(level).withValues(alpha: 0.18),
              showCheckmark: false,
              side: BorderSide.none,
              backgroundColor: Colors.transparent,
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              onSelected: (_) => onChanged(level.code),
              tooltip: 'Prioridad ${level.label.toLowerCase()}',
            ),
        ],
      ),
    );
  }
}
