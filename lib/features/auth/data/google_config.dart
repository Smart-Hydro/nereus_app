/// ID de cliente OAuth "Web" de Google (es público). Sin él, el botón
/// "Entrar con Google" no aparece y el login sigue solo con contraseña.
const googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

/// Solo cuentas de este dominio pueden entrar con Google.
const googleHostedDomain = 'smarthydro.cl';

bool get googleLoginEnabled => googleWebClientId.isNotEmpty;

/// El formulario de correo y contraseña se ofrece como alternativa a Google.
/// Con `--dart-define=NEREUS_PASSWORD_LOGIN=false` desaparece (app solo interna);
/// si Google no está configurado se muestra siempre para no dejar a nadie fuera.
const passwordLoginEnabled = bool.fromEnvironment(
  'NEREUS_PASSWORD_LOGIN',
  defaultValue: true,
);
