import 'package:nereus_app/core/json_util.dart';

/// Cargo del catálogo de la sucursal.
class JobTitleItem {
  const JobTitleItem({required this.id, required this.name});

  final String id;
  final String name;

  factory JobTitleItem.fromJson(Map<String, dynamic> json) => JobTitleItem(
    id: asString(json['id']),
    name: asString(json['name'], fallback: 'Cargo'),
  );
}
