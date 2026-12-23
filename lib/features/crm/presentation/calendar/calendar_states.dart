import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/skeleton.dart';
import 'package:nereus_app/features/crm/presentation/kpi_widgets.dart';

/// Esqueleto de la cuadrícula mientras cargan los eventos.
class CalendarSkeleton extends StatelessWidget {
  const CalendarSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonScope(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var row = 0; row < 5; row++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  for (var col = 0; col < 7; col++)
                    const Expanded(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 3),
                        child: Skeleton(height: 44, radius: 12),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Mensaje breve cuando una vista no tiene eventos.
class CalendarEmpty extends StatelessWidget {
  const CalendarEmpty({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.event_available_outlined,
            size: 32,
            color: NereusTokens.hydroBlue.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: muted),
          ),
        ],
      ),
    );
  }
}
