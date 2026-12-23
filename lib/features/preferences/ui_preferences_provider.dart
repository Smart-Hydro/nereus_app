import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/debug/nereus_log.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/preferences/ui_prefs_pending_store.dart';
import 'package:nereus_app/features/preferences/ui_preferences_repository.dart';

/// Preferencias visuales del usuario con sesión. Sin sesión no hay nada guardado.
@immutable
class UiPrefsState {
  const UiPrefsState({
    this.userId,
    this.values = const {},
    this.remoteLoaded = false,
    this.pending = const {},
  });

  final int? userId;
  final Map<String, Object?> values;

  /// `true` cuando la API respondió (o no aplica, en modo demostración).
  final bool remoteLoaded;

  /// Claves cambiadas en este navegador que la API todavía no confirmó.
  /// Solo viven en la caché local: no deben presentarse como sincronizadas.
  final Set<String> pending;

  bool get hasPendingSync => pending.isNotEmpty;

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
    Set<String>? pending,
  }) => UiPrefsState(
    userId: userId,
    values: values ?? this.values,
    remoteLoaded: remoteLoaded ?? this.remoteLoaded,
    pending: pending ?? this.pending,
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

/// `true` mientras haya cambios guardados solo en este navegador.
final uiPrefsPendingSyncProvider = Provider<bool>(
  (ref) => ref.watch(uiPreferencesProvider.select((s) => s.hasPendingSync)),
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

  bool _isCurrent(int userId, int generation) =>
      _generation == generation && state.userId == userId;

  Future<void> _hydrate(int userId, int generation) async {
    final cache = ref.read(readCacheProvider);
    try {
      final cached = await cache.getJson(uiPrefsCacheKey(userId));
      if (!_isCurrent(userId, generation)) return;
      final values = cached?['values'];
      final stored = ref.read(uiPrefsPendingStoreProvider).read(userId);
      state = state.copyWith(
        values: {
          if (values is Map) ...Map<String, Object?>.from(values),
          ...stored,
          ...state.values,
        },
        pending: {...stored.keys, ...state.pending},
      );
    } on Object catch (error, stack) {
      nereusLog('UiPreferences.cache', error, stack);
    }
    if (_fixture) {
      state = state.copyWith(remoteLoaded: true, pending: const {});
      return;
    }
    try {
      final remote = await ref.read(uiPreferencesRepositoryProvider).load();
      if (!_isCurrent(userId, generation)) return;
      // Lo que aún no está confirmado (pendiente o tocado en esta sesión)
      // gana sobre la respuesta, que puede ser anterior al PATCH.
      final local = {
        for (final key in {..._touched, ...state.pending})
          if (state.values.containsKey(key)) key: state.values[key],
      };
      state = state.copyWith(
        values: {...state.values, ...remote, ...local},
        remoteLoaded: true,
      );
      await _writeCache(userId);
      await _flushPending(userId, generation);
    } on Object catch (error, stack) {
      nereusLog('UiPreferences.load', error, stack);
      if (_isCurrent(userId, generation)) {
        state = state.copyWith(remoteLoaded: false);
      }
    }
  }

  /// Reintento acotado: un intento por clave pendiente en cada carga de sesión.
  /// Si vuelve a fallar, la clave sigue pendiente y la UI lo indica.
  Future<void> _flushPending(int userId, int generation) async {
    for (final key in state.pending.toList()) {
      if (!_isCurrent(userId, generation)) return;
      try {
        await ref.read(uiPreferencesRepositoryProvider).save({
          key: state.values[key],
        });
        if (!_isCurrent(userId, generation)) return;
        state = state.copyWith(pending: {...state.pending}..remove(key));
        await _savePending(userId);
      } on Object catch (error, stack) {
        nereusLog('UiPreferences.retry', error, stack);
      }
    }
  }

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

  /// Persistente (sobrevive a recargas): valor de cada cambio no confirmado.
  Future<void> _savePending(int userId) async {
    final unsaved = {
      for (final key in state.pending)
        if (state.values.containsKey(key)) key: state.values[key],
    };
    try {
      await ref.read(uiPrefsPendingStoreProvider).write(userId, unsaved);
    } on Object catch (error, stack) {
      nereusLog('UiPreferences.pendingWrite', error, stack);
    }
  }

  /// Guarda una preferencia del usuario actual. Devuelve `false` si la API no
  /// la confirmó: el valor queda aplicado, cacheado y marcado como pendiente.
  Future<bool> set(String key, Object? value) async {
    final userId = state.userId;
    final generation = _generation;
    _touched.add(key);
    state = state.copyWith(values: {...state.values, key: value});
    if (userId == null) return false;
    try {
      await _writeCache(userId);
    } on Object catch (error, stack) {
      nereusLog('UiPreferences.cacheWrite', error, stack);
    }
    if (_fixture) return true;
    var saved = false;
    try {
      await ref.read(uiPreferencesRepositoryProvider).save({key: value});
      saved = true;
    } on Object catch (error, stack) {
      nereusLog('UiPreferences.save', error, stack);
    }
    if (!_isCurrent(userId, generation)) return saved;
    state = state.copyWith(
      pending: saved
          ? ({...state.pending}..remove(key))
          : {...state.pending, key},
    );
    await _savePending(userId);
    return saved;
  }
}
