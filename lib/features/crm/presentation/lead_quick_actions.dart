import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/sales_routes.dart';
import 'package:nereus_app/features/crm/presentation/route_actions.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/crm_refresh.dart';
import 'package:nereus_app/features/google/send_email_dialog.dart';
import 'package:url_launcher/url_launcher.dart';

/// Operaciones rápidas sobre un contacto. Una sola implementación para la
/// agenda, la ficha y los menús del tablero y la lista.

Future<void> _launch(BuildContext context, Uri uri, String what) async {
  var opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Object {
    opened = false;
  }
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('No se pudo abrir $what.')));
  }
}

Future<void> callLead(BuildContext context, LeadItem lead) => _launch(
  context,
  Uri(
    scheme: 'tel',
    path: (lead.phone ?? '').trim().replaceAll(RegExp(r'\s'), ''),
  ),
  'la llamada',
);

Future<void> whatsappLead(BuildContext context, LeadItem lead) =>
    _launch(context, whatsappUri((lead.phone ?? '').trim(), ''), 'WhatsApp');

/// Correo desde el Gmail del usuario; queda en el historial del contacto.
Future<void> emailLead(
  BuildContext context,
  WidgetRef ref,
  LeadItem lead,
) async {
  final sent = await showSendEmailDialog(
    context,
    leadId: lead.id,
    leadName: lead.name,
    email: (lead.email ?? '').trim(),
  );
  if ((sent ?? false) && context.mounted) refreshCrm(ref);
}

/// Reunión con Meet en el Calendar del usuario, con el contacto invitado.
Future<void> meetLead(
  BuildContext context,
  WidgetRef ref,
  LeadItem lead,
) async {
  final email = (lead.email ?? '').trim();
  final result = await showDialog<MeetingResult>(
    context: context,
    builder: (_) => MeetingDialog(
      title: 'Reunión · ${lead.name}',
      leadId: lead.id,
      attendees: [if (email.isNotEmpty) email],
    ),
  );
  if (result != null && context.mounted) refreshCrm(ref);
}

/// Copia el contacto al Google Contactos del usuario (queda vinculado y se
/// mantiene sincronizado).
Future<void> saveLeadToGoogle(
  BuildContext context,
  WidgetRef ref,
  LeadItem lead,
) async {
  String message;
  try {
    await ref.read(crmRepositoryProvider).pushLeadToGoogle(lead.id);
    refreshCrm(ref);
    message = '${lead.name} quedó en tu Google Contactos.';
  } on Object catch (error) {
    message = 'Google Contactos: ${userFacingErrorMessage(error)}';
  }
  if (context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

/// Si el contacto aún no está en el Google del usuario.
bool canSaveToGoogle(LeadItem lead) => lead.links.googleContactId.isEmpty;

class LeadQuickActions extends ConsumerWidget {
  const LeadQuickActions({super.key, required this.lead, this.canWrite = true});

  final LeadItem lead;

  /// Correo, reunión y Google escriben fuera y en el historial: con permiso.
  final bool canWrite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = (lead.phone ?? '').trim();
    final email = (lead.email ?? '').trim();
    Widget button(String tooltip, IconData icon, VoidCallback? onPressed) =>
        IconButton(
          tooltip: tooltip,
          visualDensity: VisualDensity.compact,
          onPressed: onPressed,
          icon: Icon(icon, size: 20),
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(
          'Llamar',
          Icons.call_outlined,
          phone.isEmpty ? null : () => callLead(context, lead),
        ),
        button(
          'WhatsApp',
          Icons.chat_outlined,
          phone.isEmpty ? null : () => whatsappLead(context, lead),
        ),
        button(
          'Escribir un correo',
          Icons.mail_outline_rounded,
          email.isEmpty || !canWrite
              ? null
              : () => emailLead(context, ref, lead),
        ),
        button(
          'Agendar reunión con Meet',
          Icons.video_call_outlined,
          canWrite ? () => meetLead(context, ref, lead) : null,
        ),
        if (canWrite && canSaveToGoogle(lead))
          button(
            'Guardar en Google Contactos',
            Icons.cloud_upload_outlined,
            () => saveLeadToGoogle(context, ref, lead),
          ),
      ],
    );
  }
}
