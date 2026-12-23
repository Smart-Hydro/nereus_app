import 'package:flutter/foundation.dart';
import 'package:nereus_app/core/json_util.dart';

/// Contacto de la cuenta de Google del usuario, listo para volverse prospecto.
@immutable
class GoogleContact {
  const GoogleContact({
    required this.resourceName,
    required this.firstName,
    this.lastName = '',
    this.email = '',
    this.phone = '',
    this.company = '',
    this.jobTitle = '',
    this.leadId,
    this.dismissed = false,
    this.inKilde = false,
  });

  factory GoogleContact.fromJson(Map<String, dynamic> json) => GoogleContact(
    resourceName: asString(json['resource_name']),
    firstName: asString(json['first_name']),
    lastName: asString(json['last_name']),
    email: asString(json['email']),
    phone: asString(json['phone']),
    company: asString(json['company']),
    jobTitle: asString(json['job_title']),
    leadId: asStringOrNull(json['lead_id']),
    dismissed: json['dismissed'] == true,
    inKilde: json['in_kilde'] == true,
  );

  final String resourceName;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String company;
  final String jobTitle;

  /// Prospecto que ya existe para este contacto, si lo hay.
  final String? leadId;

  /// El usuario dijo que este contacto no es un prospecto.
  final bool dismissed;

  /// Ya tiene la etiqueta «Kilde - prospectos» en Google.
  final bool inKilde;

  bool get imported => leadId != null;

  bool get isNew => !imported && !dismissed;

  GoogleContact withDismissed(bool value) => GoogleContact(
    resourceName: resourceName,
    firstName: firstName,
    lastName: lastName,
    email: email,
    phone: phone,
    company: company,
    jobTitle: jobTitle,
    leadId: leadId,
    dismissed: value,
    inKilde: inKilde,
  );

  String get name {
    final full = '$firstName $lastName'.trim();
    if (full.isNotEmpty) return full;
    return email.isNotEmpty ? email : 'Sin nombre';
  }
}

/// Una página de contactos y el token para pedir la siguiente.
@immutable
class GoogleContactsPage {
  const GoogleContactsPage({
    required this.items,
    this.nextPageToken = '',
    this.lastSyncedAt,
  });

  factory GoogleContactsPage.fromJson(Map<String, dynamic> json) =>
      GoogleContactsPage(
        items: [
          for (final row in (json['items'] as List<dynamic>? ?? const []))
            GoogleContact.fromJson(row as Map<String, dynamic>),
        ],
        nextPageToken: asString(json['next_page_token']),
        lastSyncedAt: asDateTime(json['last_synced_at']),
      );

  final List<GoogleContact> items;
  final String nextPageToken;

  /// Última vez que los prospectos vinculados se sincronizaron con Google.
  final DateTime? lastSyncedAt;
}

/// Contacto que se trae a la agenda. Si [prospect] está apagado (lo normal)
/// queda solo como contacto; si Google ya lo etiquetó «Kilde - prospectos»
/// entra como prospecto.
@immutable
class GoogleContactChoice {
  const GoogleContactChoice({required this.contact, this.prospect = false});

  final GoogleContact contact;
  final bool prospect;

  bool get isProspect => prospect || contact.inKilde;

  GoogleContactChoice copyWith({bool? prospect}) => GoogleContactChoice(
    contact: contact,
    prospect: prospect ?? this.prospect,
  );

  Map<String, dynamic> toJson() => {
    'resource_name': contact.resourceName,
    'first_name': contact.firstName.isEmpty ? contact.name : contact.firstName,
    'last_name': contact.lastName,
    'email': contact.email,
    'phone': contact.phone,
    'company': contact.company,
    'prospect': isProspect,
    'in_kilde': contact.inKilde,
  };
}

/// Resultado de importar: ids creados y contactos que ya existían.
@immutable
class GoogleImportResult {
  const GoogleImportResult({this.created = 0, this.skipped = 0});
  final int created;
  final int skipped;
}

/// Qué pasó al sincronizar los prospectos vinculados con Google.
@immutable
class GoogleSyncResult {
  const GoogleSyncResult({
    this.fromGoogle = 0,
    this.toGoogle = 0,
    this.unlinked = 0,
    this.failed = 0,
    this.prospectsFromGoogle = 0,
    this.prospectsToGoogle = 0,
    this.lastSyncedAt,
  });

  factory GoogleSyncResult.fromJson(Map<String, dynamic> json) =>
      GoogleSyncResult(
        fromGoogle: asInt(json['from_google']),
        toGoogle: asInt(json['to_google']),
        unlinked: asInt(json['unlinked']),
        failed: asInt(json['failed']),
        prospectsFromGoogle: asInt(json['prospects_from_google']),
        prospectsToGoogle: asInt(json['prospects_to_google']),
        lastSyncedAt: asDateTime(json['last_synced_at']),
      );

  final int fromGoogle;
  final int toGoogle;
  final int unlinked;
  final int failed;
  final int prospectsFromGoogle;
  final int prospectsToGoogle;
  final DateTime? lastSyncedAt;

  /// Resumen para mostrar al usuario.
  String get message {
    final parts = [
      if (fromGoogle > 0) '$fromGoogle actualizado(s) desde Google',
      if (toGoogle > 0) '$toGoogle enviado(s) a Google',
      if (prospectsFromGoogle > 0)
        '$prospectsFromGoogle pasó(aron) a prospecto por la etiqueta de Google',
      if (prospectsToGoogle > 0) '$prospectsToGoogle etiquetado(s) en Google',
      if (unlinked > 0) '$unlinked desvinculado(s) por borrarse en Google',
      if (failed > 0) '$failed no se pudo(ieron) sincronizar',
    ];
    return parts.isEmpty ? 'Todo estaba al día.' : '${parts.join(' · ')}.';
  }
}
