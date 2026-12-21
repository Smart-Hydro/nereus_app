import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/nereus_brand.dart';
import 'package:nereus_app/features/auth/data/google_config.dart';
import 'package:nereus_app/features/auth/presentation/google_sign_in_button.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';

part 'login_widgets.dart';

/// Exact port of `nereus_smarthydro/src/routes/conexion.tsx` and
/// `nereus_smarthydro/src/routes/index.tsx`.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  bool _obscure = true;
  bool _showPasswordForm = !googleLoginEnabled;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// Permisos que pide el botón de Google (null = solo identidad).
  List<String>? _googleScopes;

  @override
  void initState() {
    super.initState();
    if (googleLoginEnabled) unawaited(_loadGoogleScopes());
  }

  Future<void> _loadGoogleScopes() async {
    final scopes = await ref.read(authRepositoryProvider).googleLoginScopes();
    if (mounted && scopes != null) setState(() => _googleScopes = scopes);
  }

  Future<void> _googleLogin(String idToken) => _runGoogleLogin(
    () => ref.read(sessionProvider.notifier).loginWithGoogle(idToken),
  );

  Future<void> _googleCodeLogin(String code) => _runGoogleLogin(
    () => ref.read(sessionProvider.notifier).loginWithGoogleCode(code),
  );

  Future<void> _runGoogleLogin(Future<void> Function() login) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await login();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiError
            ? error.message
            : 'No pudimos iniciar sesión con Google. Intenta de nuevo.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(sessionProvider.notifier)
          .login(
            _email.text,
            _password.text,
          );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiError
            ? error.message
            : 'No pudimos iniciar sesión. Intenta de nuevo.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 960;
    // Con Google configurado, el formulario queda detrás de un enlace y se puede
    // quitar del todo con `--dart-define=NEREUS_PASSWORD_LOGIN=false`.
    final canTogglePassword = googleLoginEnabled && passwordLoginEnabled;
    final showPasswordForm = !googleLoginEnabled || _showPasswordForm;

    final loginStage = _LoginStageCard(
      formKey: _form,
      emailController: _email,
      passwordController: _password,
      busy: _busy,
      obscure: _obscure,
      error: _error,
      showPasswordForm: showPasswordForm,
      canTogglePassword: canTogglePassword,
      onToggleObscure: () => setState(() => _obscure = !_obscure),
      onSubmit: _submit,
      onForgotPassword: () => context.go('/forgot-password'),
      onTogglePasswordForm: () =>
          setState(() => _showPasswordForm = !_showPasswordForm),
      googleButton: googleLoginEnabled
          ? GoogleSignInButton(
              busy: _busy,
              onToken: _googleLogin,
              onCode: _googleCodeLogin,
              scopes: _googleScopes,
              onError: (message) {
                if (mounted) setState(() => _error = message);
              },
            )
          : null,
    );

    return AnimatedWaterBackdrop(
      showWaterField: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: wide ? NereusTokens.spaceXl : NereusTokens.spaceMd,
                vertical: NereusTokens.spaceLg,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: wide ? 1140 : 400),
                child: wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Expanded(
                            flex: 12,
                            child: _SmartHydroDeskPitch(),
                          ),
                          const SizedBox(width: 44),
                          Expanded(
                            flex: 9,
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 380,
                                ),
                                child: loginStage,
                              ),
                            ),
                          ),
                        ],
                      )
                    : loginStage,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
