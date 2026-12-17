import 'package:nereus_app/core/json_util.dart';

/// Canal de contacto creado por la sucursal (se suma a los cuatro base).
class ContactChannelItem {
  const ContactChannelItem({required this.code, required this.name});

  final String code;
  final String name;

  factory ContactChannelItem.fromJson(Map<String, dynamic> json) =>
      ContactChannelItem(
        code: asString(json['code']),
        name: asString(json['name'], fallback: 'Canal'),
      );
}
