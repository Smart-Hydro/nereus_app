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

  bool get imported => leadId != null;

  String get name {
    final full = '$firstName $lastName'.trim();
    if (full.isNotEmpty) return full;
    return email.isNotEmpty ? email : 'Sin nombre';
  }
}

/// Una página de contactos y el token para pedir la siguiente.
@immutable
class GoogleContactsPage {
  const GoogleContactsPage({required this.items, this.nextPageToken = ''});

  factory GoogleContactsPage.fromJson(Map<String, dynamic> json) =>
      GoogleContactsPage(
        items: [
          for (final row in (json['items'] as List<dynamic>? ?? const []))
            GoogleContact.fromJson(row as Map<String, dynamic>),
        ],
        nextPageToken: asString(json['next_page_token']),
      );

  final List<GoogleContact> items;
  final String nextPageToken;
}

/// Cómo se importa un contacto: su tipo y, si lo refirieron, quién.
@immutable
class GoogleContactChoice {
  const GoogleContactChoice({
    required this.contact,
    this.relationType = 'PROSPECT',
    this.referredByName = '',
    this.referredByRelation = '',
  });

  final GoogleContact contact;
  final String relationType;
  final String referredByName;
  final String referredByRelation;

  GoogleContactChoice copyWith({
    String? relationType,
    String? referredByName,
    String? referredByRelation,
  }) => GoogleContactChoice(
    contact: contact,
    relationType: relationType ?? this.relationType,
    referredByName: referredByName ?? this.referredByName,
    referredByRelation: referredByRelation ?? this.referredByRelation,
  );

  Map<String, dynamic> toJson() => {
    'resource_name': contact.resourceName,
    'first_name': contact.firstName.isEmpty ? contact.name : contact.firstName,
    'last_name': contact.lastName,
    'email': contact.email,
    'phone': contact.phone,
    'company': contact.company,
    'relation_type': relationType,
    'referred_by_name': referredByName.trim(),
    'referred_by_relation': referredByName.trim().isEmpty
        ? ''
        : referredByRelation,
  };
}

/// Resultado de importar: ids creados y contactos que ya existían.
@immutable
class GoogleImportResult {
  const GoogleImportResult({this.created = 0, this.skipped = 0});
  final int created;
  final int skipped;
}
