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

/// Copia editable del demo (solo modo fixture).
final _fixtureSectors = <Sector>[...demoSectors];

/// Catálogo opcional: sin él, el pipeline sigue funcionando sin sector.
final sectorsProvider = FutureProvider.autoDispose<List<Sector>>((ref) async {
  if (ref.watch(dataModeProvider) == NereusDataMode.fixture) {
    return List.of(_fixtureSectors);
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

/// Altas, cambios y bajas del catálogo (solo Líder o admin en la API).
class SectorActions {
  SectorActions(this._ref);

  final WidgetRef _ref;

  bool get _fixture => _ref.read(dataModeProvider) == NereusDataMode.fixture;

  Future<Sector> create(String name) async {
    if (_fixture) {
      final item = Sector(id: 'sec-${_fixtureSectors.length + 1}', name: name);
      _fixtureSectors.add(item);
      _ref.invalidate(sectorsProvider);
      return item;
    }
    final response = await _ref
        .read(dioProvider)
        .post<Map<String, dynamic>>('/api/crm/sectors/', data: {'name': name});
    _ref.invalidate(sectorsProvider);
    return Sector(
      id: asString(response.data?['id']),
      name: asString(response.data?['name'], fallback: name),
    );
  }

  Future<void> rename(String id, String name) async {
    if (_fixture) {
      final i = _fixtureSectors.indexWhere((s) => s.id == id);
      if (i >= 0) _fixtureSectors[i] = Sector(id: id, name: name);
    } else {
      await _ref
          .read(dioProvider)
          .patch<dynamic>('/api/crm/sectors/$id/', data: {'name': name});
    }
    _ref.invalidate(sectorsProvider);
  }

  Future<void> delete(String id) async {
    if (_fixture) {
      _fixtureSectors.removeWhere((s) => s.id == id);
    } else {
      await _ref.read(dioProvider).delete<dynamic>('/api/crm/sectors/$id/');
    }
    _ref.invalidate(sectorsProvider);
  }
}
