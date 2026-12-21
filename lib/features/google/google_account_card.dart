import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/google/google_connect.dart';
import 'package:nereus_app/features/google/google_repository.dart';

/// Tarjeta de Perfil: estado de la cuenta de Google del usuario (Gmail,
/// Calendar y Drive) y acciones para conectarla o desconectarla.
class GoogleAccountCard extends ConsumerStatefulWidget {
  const GoogleAccountCard({super.key});

  @override
  ConsumerState<GoogleAccountCard> createState() => _GoogleAccountCardState();
}

class _GoogleAccountCardState extends ConsumerState<GoogleAccountCard> {
  bool _busy = false;
  String? _error;

  Future<void> _connect() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await startGoogleConnect(ref);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiError ? error.message : 'No pudimos abrir Google.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect(String? email) async {
    final ok = await confirmAction(
      context,
      title: 'Desconectar Google',
      message:
          'Nereus dejará de enviar correos y crear eventos con '
          '${email ?? 'tu cuenta'}. Puedes volver a conectarla cuando quieras.',
      confirmLabel: 'Desconectar',
      destructive: true,
    );
    if (!ok) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(googleRepositoryProvider).disconnect();
      ref.invalidate(googleStatusProvider);
    } on Object catch (error) {
      if (mounted) setState(() => _error = userFacingErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final snap = ref.watch(googleStatusProvider);
    final ink = NereusTokens.text(context);
    final status = snap.value;

    final String subtitle;
    Widget? action;
    if (snap.isLoading && status == null) {
      subtitle = 'Revisando la conexión…';
    } else if (snap.hasError) {
      subtitle = 'No pudimos revisar la conexión con Google.';
      action = TextButton(
        onPressed: () => ref.invalidate(googleStatusProvider),
        child: const Text('Reintentar'),
      );
    } else if (status != null && status.connected) {
      subtitle = switch (status.mode) {
        'delegated' =>
          'Conectada: ${status.email ?? ''}. Smart Hydro la habilita '
              'para todo el dominio, no tienes que hacer nada.',
        'shared' =>
          'Usa la cuenta común de Smart Hydro. Los correos salen con tu '
              'nombre y las respuestas llegan a ${status.email ?? 'tu correo'}.',
        _ => 'Conectada: ${status.email ?? ''}.',
      };
      if (status.canDisconnect) {
        action = TextButton(
          onPressed: _busy ? null : () => _disconnect(status.email),
          child: const Text('Desconectar'),
        );
      }
    } else if (status != null && status.canConnect) {
      subtitle =
          'Conéctala para enviar correos desde tu Gmail y agendar en tu '
          'calendario sin salir de Nereus.';
      action = FilledButton.icon(
        onPressed: _busy ? null : _connect,
        icon: const Icon(Icons.link, size: 18),
        label: const Text('Conectar'),
      );
    } else {
      subtitle =
          'La conexión con Google todavía no está habilitada en este '
          'servidor. Pídele al administrador que la configure.';
    }

    return GlassCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      status?.connected ?? false
                          ? Icons.check_circle_outline
                          : Icons.mail_outline,
                      color: ink,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Cuenta de Google',
                      style: TextStyle(
                        color: ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                if (action != null) action,
              ],
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: TextStyle(color: ink, fontSize: 13.5, height: 1.4),
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(
                _error!,
                style: const TextStyle(color: NereusTokens.danger),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
