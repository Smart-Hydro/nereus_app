import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/dirty_guard.dart';
import 'package:nereus_app/features/fichas/presentation/levantamiento_fill_screen.dart';

/// Ver o llenar el levantamiento sin salir de la oportunidad: panel lateral en
/// escritorio y hoja casi completa en móvil. Devuelve `true` si se guardó.
Future<bool?> showOpportunitySurvey(
  BuildContext context, {
  required String surveyId,
  String? clientId,
}) {
  final parent = context;
  Widget form(BuildContext context, ValueChanged<bool> setDirty) {
    return LevantamientoFillScreen(
      surveyId: surveyId,
      clientId: clientId,
      onDirtyChanged: setDirty,
      onSaved: () => Navigator.of(context).pop(true),
      // Otro punto de captación: se cierra este y se abre el nuevo.
      onOpenSurvey: (id) {
        Navigator.of(context).pop(true);
        if (!parent.mounted) return;
        showOpportunitySurvey(parent, surveyId: id, clientId: clientId);
      },
    );
  }

  final wide = MediaQuery.sizeOf(context).width >= 960;
  if (wide) {
    return showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(NereusTokens.spaceLg),
        child: SizedBox(
          width: 880,
          height: 720,
          child: DirtyGuard(builder: form),
        ),
      ),
    );
  }
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.94,
      child: DirtyGuard(builder: form),
    ),
  );
}
