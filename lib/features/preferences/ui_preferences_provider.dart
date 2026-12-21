import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/debug/nereus_log.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/preferences/ui_preferences_repository.dart';

/// Preferencias visuales del usuario con sesión. Sin sesión no hay nada guardado.
@immutable
class UiPrefsState {
  const UiPrefsState({
    this.userId,
    this.values = const {},
    this.remoteLoaded = false,
  });

  final int? userId;
  final Map<String, Object?> values;

  /// `true` cuando la API respondió (o no aplica, en modo demostración).
  final bool remoteLoaded;

  String? string(String key) {
    final v = values[key];
    return v is String ? v : null;
  }

  List<String>? stringList(String key) {
    final v = values[key];
    if (v is! List) return null;
    return v.whereType<String>().toList();
  }

  UiPrefsState copyWith({
    Map<String, Object?>? values,
    bool? remoteLoaded,
  }) => UiPrefsState(
    userId: userId,
    values: values ?? this.values,
    remoteLoaded: remoteLoaded ?? this.remoteLoaded,
  );
}

final uiPreferencesRepositoryProvider = Provider<UiPreferencesRepository>(
  (ref) => UiPreferencesRepository(dio: ref.watch(dioProvider)),
);

/// Clave de caché por usuario: nunca se comparte entre cuentas del mismo navegador.
String uiPrefsCacheKey(int userId) => 'ui_prefs.$userId';

final uiPreferencesProvider = NotifierProvider<UiPreferences, UiPrefsState>(
  UiPreferences.new,
);

class UiPreferences extends Notifier<UiPrefsState> {
  // Claves que el usuario cambió en esta cuenta: ni la caché ni la respuesta
  // de carga (anterior al PATCH) las pueden pisar.
  final Set<String> _touched = <String>{};
  // Cada build (cambio de sesión) abre una generación; una carga vieja no escribe.
  int _generation = 0;

  @override
  UiPrefsState build() {
    _touched.clear();
    final generation = ++_generation;
    final userId = ref.watch(
      sessionProvider.select((s) => s.value?.user?.id),
    );
    if (userId == null) return const UiPrefsState();
    // Cada cambio de cuenta reconstruye el estado: nada se hereda.
    Future<void>.microtask(() => _hydrate(userId, generation));
    return UiPrefsState(userId: userId);
  }

  bool get _fixture => ref.read(dataModeProvider) == NereusDataMode.fixture;

  Future<void> _hydrate(int userId, int generation) async {
    final cache = ref.read(readCacheProvider);
    try {
      final cached = await cache.getJson(uiPrefsCacheKey(userId));
      if (!_isCurrent(userId, generation)) return;
      final values = cached?['values'];
      if (values is Map) {
        state = state.copyWith(
          values: {...Map<String, Object?>.from(values), ...state.values},
        );
      }
    } on Object catch (error, stack) {
      nereusLog('UiPreferences.cache', error, stack);
    }
    if (_fixture) {
      state = state.copyWith(remoteLoaded: true);
      return;
    }
    try {
      final remote = await ref.read(uiPreferencesRepositoryProvider).load();
      if (!_isCurrent(userId, generation)) return;
      state = state.copyWith(
        // Lo guardado en el servidor manda; lo que el usuario tocó mientras
        // cargaba ya fue enviado y vuelve en la respuesta.
        values: {
          ...state.values,
          ...remote,
          for (final key in _touched)
            if (state.values.containsKey(key)) key: state.values[key],
        },
        remoteLoaded: true,
      );
      await _writeCache(userId);
    } on Object catch (error, stack) {
      nereusLog('UiPreferences.load', error, stack);
      if (_isCurrent(userId, generation)) {
        state = state.copyWith(remoteLoaded: false);
      }
    }
  }

  bool _isCurrent(int userId, int generation) =>
      _generation == generation && state.userId == userId;

  /// Mezcla con lo ya guardado para no borrar valores que aún no se cargaron.
  Future<void> _writeCache(int userId) async {
    final cache = ref.read(readCacheProvider);
    final cached = await cache.getJson(uiPrefsCacheKey(userId));
    final previous = cached?['values'];
    await cache.putJson(uiPrefsCacheKey(userId), {
      'values': {
        if (previous is Map) ...Map<String, Object?>.from(previous),
        ...state.values,
      },
    });
  }

  /// Guarda una preferencia del usuario actual. Devuelve `false` si no se pudo
  /// enviar; el valor queda aplicado en la sesión igual.
  Future<bool> set(String key, Object? value) async {
    final userId = state.userId;
    _touched.add(key);
    state = state.copyWith(values: {...state.values, key: value});
    if (userId == null) return false;
    try {
      await _writeCache(userId);
    } on Object catch (error, stack) {
      nereusLog('UiPreferences.cacheWrite', error, stack);
    }
    if (_fixture) return true;
    try {
      await ref.read(uiPreferencesRepositoryProvider).save({key: value});
      return true;
    } on Object catch (error, stack) {
      nereusLog('UiPreferences.save', error, stack);
      return false;
    }
  }
}
