import 'package:nereus_app/core/json_util.dart';

/// Canal de contacto creado por la sucursal (se suma a los cuatro base).
class ContactChannelItem {
  const ContactChannelItem({
    required this.code,
    required this.name,
    this.id = '',
  });

  final String id;
  final String code;
  final String name;

  factory ContactChannelItem.fromJson(Map<String, dynamic> json) =>
      ContactChannelItem(
        id: asString(json['id']),
        code: asString(json['code']),
        name: asString(json['name'], fallback: 'Canal'),
      );
}
