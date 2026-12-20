/// ID de cliente OAuth "Web" de Google (es público). Sin él, el botón
/// "Entrar con Google" no aparece y el login sigue solo con contraseña.
const googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

/// Solo cuentas de este dominio pueden entrar con Google.
const googleHostedDomain = 'smarthydro.cl';

bool get googleLoginEnabled => googleWebClientId.isNotEmpty;
