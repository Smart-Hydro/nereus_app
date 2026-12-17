import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/presentation/kilde_flow.dart';

/// Color de cada estado de cotización; el mismo en la lista, la tarjeta y la
/// oportunidad.
Color quoteStatusColor(String status, {bool expired = false}) {
  if (expired) return NereusTokens.danger;
  return switch (status) {
    'accepted' => NereusTokens.emerald,
    'sent' => NereusTokens.hydroBlue,
    'objected' => NereusTokens.amber,
    'rejected' || 'expired' => NereusTokens.danger,
    _ => NereusTokens.slateMuted,
  };
}

/// Etiqueta de estado con punto y fondo suave.
class QuoteStatusChip extends StatelessWidget {
  const QuoteStatusChip({
    required this.status,
    this.expired = false,
    super.key,
  });

  final String status;
  final bool expired;

  @override
  Widget build(BuildContext context) {
    final tone = NereusTokens.readable(
      context,
      quoteStatusColor(status, expired: expired),
    );
    final label = expired
        ? 'Vencida'
        : quoteStatusLabel(status.isEmpty ? 'draft' : status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: tone,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
