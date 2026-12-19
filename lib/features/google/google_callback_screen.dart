import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/features/google/google_connect.dart';
import 'package:nereus_app/features/google/google_repository.dart';

/// Destino al que Google devuelve al usuario: termina de conectar la cuenta.
class GoogleCallbackScreen extends ConsumerStatefulWidget {
  const GoogleCallbackScreen({super.key, this.code, this.state, this.error});

  final String? code;
  final String? state;
  final String? error;

  @override
  ConsumerState<GoogleCallbackScreen> createState() => _State();
}

class _State extends ConsumerState<GoogleCallbackScreen> {
  String? _email;
  String? _error;

  @override
  void initState() {
    super.initState();
    _finish();
  }

  Future<void> _finish() async {
    final code = widget.code;
    final state = widget.state;
    if (widget.error != null || code == null || state == null) {
      setState(
        () => _error = 'No autorizaste el acceso a tu cuenta de Google.',
      );
      return;
    }
    try {
      final email = await ref
          .read(googleRepositoryProvider)
          .finishConnect(
            code: code,
            state: state,
            redirectUri: googleCallbackUrl(),
          );
      ref.invalidate(googleStatusProvider);
      if (mounted) setState(() => _email = email);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiError
            ? error.message
            : 'No pudimos conectar tu cuenta de Google.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final done = _email != null;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_error == null && !done) const CircularProgressIndicator(),
                if (done) ...[
                  const Icon(Icons.check_circle_outline, size: 40),
                  const SizedBox(height: 12),
                  Text(
                    'Conectaste $_email',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Ya puedes enviar correos a tus prospectos desde Nereus.',
                    textAlign: TextAlign.center,
                  ),
                ],
                if (_error != null) Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 20),
                if (done || _error != null)
                  FilledButton(
                    onPressed: () => context.go('/prospectos'),
                    child: const Text('Volver a Prospectos'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
