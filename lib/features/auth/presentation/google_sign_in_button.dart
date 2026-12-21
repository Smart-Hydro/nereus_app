import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:nereus_app/features/auth/data/google_config.dart';
import 'package:nereus_app/features/auth/presentation/google_g_logo.dart';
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

/// "Entrar con Google". Con [scopes] (web), el mismo clic abre el popup de
/// Google que identifica a la persona y le pide permiso para su Gmail,
/// Calendar y Drive: entrega un código ([onCode]) que la API canjea. Sin
/// [scopes], usa el botón oficial y entrega solo el `id_token` ([onToken]).
/// No se muestra si no hay un ID de cliente configurado.
class GoogleSignInButton extends StatefulWidget {
  const GoogleSignInButton({
    super.key,
    required this.onToken,
    required this.onError,
    this.onCode,
    this.scopes,
    this.busy = false,
  });

  final void Function(String idToken) onToken;
  final void Function(String code)? onCode;
  final void Function(String message) onError;

  /// Permisos a pedir al entrar (los entrega la API).
  final List<String>? scopes;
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

  /// Popup de Google con identidad y permisos en un solo paso.
  Future<void> _codeSignIn(List<String> scopes) async {
    try {
      final grant = await GoogleSignIn.instance.authorizationClient
          .authorizeServer(scopes);
      final code = grant?.serverAuthCode;
      if (code == null || code.isEmpty) {
        widget.onError('Google no entregó la autorización. Intenta de nuevo.');
        return;
      }
      widget.onCode?.call(code);
    } on GoogleSignInException catch (error) {
      if (error.code != GoogleSignInExceptionCode.canceled) {
        widget.onError('No pudimos entrar con Google. Intenta de nuevo.');
      }
    } on Object {
      widget.onError('No pudimos entrar con Google. Intenta de nuevo.');
    }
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
    final scopes = widget.scopes;
    if (kIsWeb && scopes != null && widget.onCode != null) {
      return _CodeButton(
        busy: widget.busy,
        onPressed: () => _codeSignIn(scopes),
      );
    }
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

/// Botón con el estilo del de Google (blanco, borde fino, «G» de color).
class _CodeButton extends StatelessWidget {
  const _CodeButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 44,
      child: OutlinedButton(
        onPressed: busy ? null : onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF1F1F1F),
          side: const BorderSide(color: Color(0xFFDADCE0)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
        child: Row(
          children: [
            const GoogleGLogo(),
            Expanded(
              child: Text(
                busy ? 'Entrando…' : 'Iniciar sesión con Google',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 18),
          ],
        ),
      ),
    );
  }
}
