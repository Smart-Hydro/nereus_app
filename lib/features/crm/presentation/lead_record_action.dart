import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/providers/crm_refresh.dart';

/// Ejecuta un cambio en la ficha, refresca el CRM y avisa si falla.
Future<bool> runLeadRecordAction(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function() action,
) async {
  try {
    await action();
  } on Object catch (error) {
    if (context.mounted) showFriendlyError(context, error);
    return false;
  }
  if (context.mounted) refreshCrm(ref);
  return true;
}

/// El API solo deja editar o borrar al autor o a un líder.
bool canManageLeadRecord(WidgetRef ref, int? ownerId) {
  final session = ref.watch(sessionProvider).value;
  if (session == null) return false;
  final user = session.user;
  return (ownerId != null && ownerId == user?.id) ||
      (user?.isSuperuser ?? false) ||
      kildeSeesTeam(session.currentBranch?.roleCode);
}
