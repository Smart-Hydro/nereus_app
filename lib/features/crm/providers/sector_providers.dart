import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/json_util.dart';
import 'package:nereus_app/core/providers.dart';

@immutable
class Sector {
  const Sector({required this.id, required this.name});

  final String id;
  final String name;
}

const demoSectors = [
  Sector(id: 'sec-agricola', name: 'Agrícola'),
  Sector(id: 'sec-apr', name: 'Agua potable rural'),
  Sector(id: 'sec-industrial', name: 'Industrial'),
];

/// Catálogo opcional: sin él, el pipeline sigue funcionando sin sector.
final sectorsProvider = FutureProvider.autoDispose<List<Sector>>((ref) async {
  if (ref.watch(dataModeProvider) == NereusDataMode.fixture) {
    return demoSectors;
  }
  try {
    final response = await ref
        .watch(dioProvider)
        .get<dynamic>(
          '/api/crm/sectors/',
          queryParameters: {'page_size': 100, 'is_active': true},
        );
    return [
      for (final row in asResults(response.data))
        Sector(id: asString(row['id']), name: asString(row['name'])),
    ];
  } on Object {
    return const [];
  }
});
