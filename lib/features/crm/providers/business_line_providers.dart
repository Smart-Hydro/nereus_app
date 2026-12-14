import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/json_util.dart';
import 'package:nereus_app/core/providers.dart';

@immutable
class BusinessLine {
  const BusinessLine({required this.id, required this.name});

  final String id;
  final String name;
}

const demoBusinessLines = [
  BusinessLine(id: 'bl-telemetria', name: 'Telemetría'),
  BusinessLine(id: 'bl-tratamiento', name: 'Tratamiento de aguas'),
];

/// Catálogo opcional: si el API no lo entrega, los formularios siguen sin él.
final businessLinesProvider = FutureProvider.autoDispose<List<BusinessLine>>((
  ref,
) async {
  if (ref.watch(dataModeProvider) == NereusDataMode.fixture) {
    return demoBusinessLines;
  }
  try {
    final response = await ref
        .watch(dioProvider)
        .get<dynamic>(
          '/api/crm/business-lines/',
          queryParameters: {'page_size': 100},
        );
    return [
      for (final row in asResults(response.data))
        BusinessLine(id: asString(row['id']), name: asString(row['name'])),
    ];
  } on Object {
    return const [];
  }
});
