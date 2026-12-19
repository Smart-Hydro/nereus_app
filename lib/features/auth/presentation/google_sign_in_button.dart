import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:nereus_app/features/auth/data/google_config.dart';
import 'package:nereus_app/features/auth/presentation/google_web_button_stub.dart'
    if (dart.library.js_interop) 'package:nereus_app/features/auth/presentation/google_web_button_web.dart';

Future<void>? _initialized;

Future<void>
_ensureInitialized() => _initialized ??= GoogleSignIn.instance.initialize(
  clientId: kIsWeb ? googleWebClientId : null,
  // En Android el token se emite para el cliente Web: es el que valida la API.
  serverClientId: kIsWeb ? null : googleWebClientId,
  hostedDomain: googleHostedDomain,
);

/// "Entrar con Google": entrega el `id_token` para que la API lo valide.
/// No se muestra si no hay un ID de cliente configurado.
class GoogleSignInButton extends StatefulWidget {
  const GoogleSignInButton({
    super.key,
    required this.onToken,
    required this.onError,
    this.busy = false,
  });

  final void Function(String idToken) onToken;
  final void Function(String message) onError;
  final bool busy;

  @override
  State<GoogleSignInButton> createState() => _GoogleSignInButtonState();
}

class _GoogleSignInButtonState extends State<GoogleSignInButton> {
  StreamSubscription<GoogleSignInAuthenticationEvent>? _events;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    if (!googleLoginEnabled) return;
    unawaited(_init());
  }

  Future<void> _init() async {
    try {
      await _ensureInitialized();
      _events = GoogleSignIn.instance.authenticationEvents.listen(
        _onEvent,
        onError: (Object _) =>
            widget.onError('No pudimos entrar con Google. Intenta de nuevo.'),
      );
      if (mounted) setState(() => _ready = true);
    } on Object {
      if (mounted) widget.onError('El acceso con Google no está disponible.');
    }
  }

  void _onEvent(GoogleSignInAuthenticationEvent event) {
    if (event is! GoogleSignInAuthenticationEventSignIn) return;
    final token = event.user.authentication.idToken;
    if (token == null || token.isEmpty) {
      widget.onError('Google no entregó la credencial. Intenta de nuevo.');
      return;
    }
    widget.onToken(token);
  }

  Future<void> _mobileSignIn() async {
    try {
      // El resultado llega por `authenticationEvents`.
      await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (error) {
      if (error.code != GoogleSignInExceptionCode.canceled) {
        widget.onError('No pudimos entrar con Google. Intenta de nuevo.');
      }
    }
  }

  @override
  void dispose() {
    unawaited(_events?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!googleLoginEnabled || !_ready) return const SizedBox.shrink();
    if (kIsWeb) {
      return IgnorePointer(
        ignoring: widget.busy,
        child: Center(child: googleWebButton()),
      );
    }
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        onPressed: widget.busy ? null : _mobileSignIn,
        icon: const Icon(Icons.account_circle_outlined),
        label: const Text('Entrar con Google'),
      ),
    );
  }
}
