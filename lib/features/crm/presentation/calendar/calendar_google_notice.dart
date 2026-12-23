import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/presentation/kpi_widgets.dart';

/// Estado del acceso a Google que muestra el aviso.
enum CalendarGoogleIssue { notConnected, notConfigured, failed }

/// Aviso claro cuando no se pueden leer los calendarios de Google. Nunca
/// muestra la respuesta cruda del API. «Conectar Google» lleva a Perfil, donde
/// está la tarjeta «Cuenta de Google».
class CalendarGoogleNotice extends StatelessWidget {
  const CalendarGoogleNotice({
    super.key,
    required this.issue,
    this.onRetry,
    this.onBeforeConnect,
  });

  final CalendarGoogleIssue issue;
  final VoidCallback? onRetry;

  /// Se llama antes de navegar (p. ej. para cerrar un diálogo).
  final VoidCallback? onBeforeConnect;

  @override
  Widget build(BuildContext context) {
    final muted = inkOf(context);
    final (title, body) = switch (issue) {
      CalendarGoogleIssue.notConnected => (
        'Google no está conectado',
        'Conecta tu cuenta para ver tus calendarios de Google junto a la '
            'agenda de Kilde. Lo haces en Perfil, en Cuenta de Google.',
      ),
      CalendarGoogleIssue.notConfigured => (
        'Google aún no está habilitado',
        'La conexión con Google no está disponible en este entorno. '
            'Kilde sigue mostrando tu agenda.',
      ),
      CalendarGoogleIssue.failed => (
        'No pudimos cargar tus calendarios de Google',
        'Tu agenda de Kilde sigue disponible. Intenta de nuevo en un momento.',
      ),
    };
    final action = switch (issue) {
      CalendarGoogleIssue.notConnected => FilledButton.icon(
        key: const ValueKey('calendar-connect-google'),
        onPressed: () {
          onBeforeConnect?.call();
          GoRouter.of(context).go('/profile');
        },
        icon: const Icon(Icons.link_rounded, size: 18),
        label: const Text('Conectar Google'),
      ),
      CalendarGoogleIssue.failed when onRetry != null => OutlinedButton.icon(
        key: const ValueKey('calendar-retry-google'),
        onPressed: onRetry,
        icon: const Icon(Icons.refresh_rounded, size: 18),
        label: const Text('Reintentar'),
      ),
      _ => null,
    };
    return Container(
      key: const ValueKey('calendar-google-notice'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: NereusTokens.hydroBlue.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(NereusTokens.radiusMd),
        border: Border.all(
          color: NereusTokens.hydroBlue.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.event_busy_outlined,
            size: 22,
            color: NereusTokens.hydroBlue,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(body, style: TextStyle(fontSize: 12.5, color: muted)),
                if (action != null) ...[const SizedBox(height: 10), action],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
