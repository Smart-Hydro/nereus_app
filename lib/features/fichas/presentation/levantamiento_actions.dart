import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/domain/survey_link.dart';
import 'package:nereus_app/features/fichas/providers/fichas_provider.dart';

/// Copia el enlace público del formulario, si ya tiene uno.
Future<void> copyLevantamientoLink(
  BuildContext context,
  Levantamiento row, {
  required bool demo,
}) async {
  final slug = row.slug;
  if (slug == null || slug.isEmpty) {
    showFriendlyError(
      context,
      const ApiError(message: 'Este levantamiento todavía no tiene enlace.'),
    );
    return;
  }
  await Clipboard.setData(
    ClipboardData(text: levantamientoShareUrl(slug, demo: demo)),
  );
  if (context.mounted) showFriendlyOk(context, 'Enlace copiado');
}

/// Pide confirmación y borra el levantamiento.
Future<void> deleteLevantamiento(
  BuildContext context,
  WidgetRef ref,
  Levantamiento row,
) async {
  final confirmed = await confirmAction(
    context,
    title: 'Borrar levantamiento',
    message: 'Se borrará "${row.title}". Esta acción no se puede deshacer.',
    confirmLabel: 'Borrar',
    destructive: true,
  );
  if (!confirmed || !context.mounted) return;
  try {
    await ref.read(levantamientoRepositoryProvider).delete(row.id);
    ref.invalidate(levantamientosProvider);
    ref.invalidate(levantamientoRespuestasProvider);
    if (context.mounted) showFriendlyOk(context, 'Levantamiento borrado.');
  } on Object catch (error) {
    if (context.mounted) showFriendlyError(context, error);
  }
}
