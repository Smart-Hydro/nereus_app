import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/debug/nereus_log.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cambios hechos en este navegador que la API todavía no confirmó.
/// Debe sobrevivir a recargas: la caché de lectura en web es solo memoria.
abstract class UiPrefsPendingStore {
  Map<String, Object?> read(int userId);

  Future<void> write(int userId, Map<String, Object?> pending);
}

class PrefsPendingStore implements UiPrefsPendingStore {
  PrefsPendingStore(this._prefs);

  final SharedPreferences _prefs;

  static String keyFor(int userId) => 'ui_prefs.pending.$userId';

  @override
  Map<String, Object?> read(int userId) {
    final raw = _prefs.getString(keyFor(userId));
    if (raw == null) return const {};
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return const {};
    return Map<String, Object?>.from(decoded);
  }

  @override
  Future<void> write(int userId, Map<String, Object?> pending) async {
    if (pending.isEmpty) {
      await _prefs.remove(keyFor(userId));
      return;
    }
    await _prefs.setString(keyFor(userId), jsonEncode(pending));
  }
}

/// Respaldo en memoria (pruebas o si no hay almacenamiento local).
class MemoryPendingStore implements UiPrefsPendingStore {
  MemoryPendingStore([Map<int, Map<String, Object?>>? byUser])
    : _byUser = byUser ?? <int, Map<String, Object?>>{};

  final Map<int, Map<String, Object?>> _byUser;

  @override
  Map<String, Object?> read(int userId) => _byUser[userId] ?? const {};

  @override
  Future<void> write(int userId, Map<String, Object?> pending) async {
    if (pending.isEmpty) {
      _byUser.remove(userId);
    } else {
      _byUser[userId] = Map<String, Object?>.from(pending);
    }
  }
}

final uiPrefsPendingStoreProvider = Provider<UiPrefsPendingStore>((ref) {
  try {
    return PrefsPendingStore(ref.watch(sharedPreferencesProvider));
  } on Object catch (error, stack) {
    nereusLog('uiPrefsPendingStoreProvider', error, stack);
    return MemoryPendingStore();
  }
});
