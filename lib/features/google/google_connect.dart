import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/features/google/google_repository.dart';
import 'package:url_launcher/url_launcher.dart';

/// Dirección a la que Google devuelve al usuario. Debe estar registrada como
/// «URI de redireccionamiento autorizado» en el cliente OAuth.
String googleCallbackUrl() {
  final path = Uri.base.path;
  const marker = '/nereus_app';
  final prefix = path.contains(marker) ? marker : '';
  return '${Uri.base.origin}$prefix/google/callback';
}

/// Lleva al usuario a Google para autorizar su cuenta. Solo web: en el
/// teléfono se conecta una vez desde el computador.
Future<void> startGoogleConnect(WidgetRef ref) async {
  final url = await ref
      .read(googleRepositoryProvider)
      .connectUrl(googleCallbackUrl());
  await launchUrl(
    Uri.parse(url),
    webOnlyWindowName: '_self',
    mode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
  );
}
