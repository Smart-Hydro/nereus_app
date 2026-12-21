import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
// Override no se reexporta desde flutter_riverpod; el tipo viene de riverpod.
// ignore: depend_on_referenced_packages
import 'package:riverpod/misc.dart' show Override;
import 'package:nereus_app/core/cache/read_cache.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/features/preferences/ui_preferences_provider.dart';
import 'package:nereus_app/features/preferences/ui_preferences_repository.dart';

/// Repositorio falso de preferencias: un mapa en memoria que simula la API.
class FakeUiPrefsRepo extends UiPreferencesRepository {
  FakeUiPrefsRepo(this.store) : super(dio: Dio());

  final Map<String, Object?> store;

  @override
  Future<Map<String, Object?>> load() async => Map<String, Object?>.from(store);

  @override
  Future<Map<String, Object?>> save(Map<String, Object?> patch) async {
    store.addAll(patch);
    return Map<String, Object?>.from(store);
  }
}

/// Overrides para pantallas que leen preferencias del usuario en tests.
List<Override> uiPrefsOverrides(Map<String, Object?> store) => [
  uiPreferencesRepositoryProvider.overrideWithValue(FakeUiPrefsRepo(store)),
  readCacheProvider.overrideWithValue(ReadCache.memory()),
];

/// Envuelve un árbol de prueba con las preferencias de usuario en memoria.
Widget scoped(Widget child, [Map<String, Object?>? store]) => ProviderScope(
  overrides: uiPrefsOverrides(store ?? <String, Object?>{}),
  child: child,
);
