import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/cache/read_cache.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/features/auth/domain/session_models.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/preferences/ui_preferences_provider.dart';
import 'package:nereus_app/features/preferences/ui_preferences_repository.dart';

/// Repositorio que responde cuando el test lo decide (carga o guardado lentos).
class _GatedRepo extends UiPreferencesRepository {
  _GatedRepo(this.onLoad, this.onSave) : super(dio: Dio());
  final Future<Map<String, Object?>> Function() onLoad;
  final Future<Map<String, Object?>> Function(Map<String, Object?>) onSave;

  @override
  Future<Map<String, Object?>> load() => onLoad();

  @override
  Future<Map<String, Object?>> save(Map<String, Object?> patch) =>
      onSave(patch);
}

int _currentUser = 1;

class _UserSession extends Session {
  @override
  AuthSession build() => AuthSession(
    token: 't',
    branchId: '1',
    user: SessionUser(id: _currentUser, email: 'u$_currentUser@nereus.test'),
  );
}

ProviderContainer _container({
  required int userId,
  required UiPreferencesRepository repo,
  required ReadCache cache,
}) {
  _currentUser = userId;
  final c = ProviderContainer(
    overrides: [
      sessionProvider.overrideWith(_UserSession.new),
      readCacheProvider.overrideWithValue(cache),
      uiPreferencesRepositoryProvider.overrideWithValue(repo),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  test(
    'un cambio hecho mientras carga no lo pisa la respuesta vieja',
    () async {
      final load = Completer<Map<String, Object?>>();
      final repo = _GatedRepo(
        () => load.future,
        (patch) async => patch,
      );
      final c = _container(userId: 1, repo: repo, cache: ReadCache.memory());
      c.read(uiPreferencesProvider);
      await _settle();

      final pending = c
          .read(uiPreferencesProvider.notifier)
          .set('theme', 'dark');
      // La respuesta de carga llega después y trae el valor anterior al PATCH.
      load.complete({'theme': 'light', 'locale': 'en'});
      await pending;
      await _settle();

      final values = c.read(uiPreferencesProvider).values;
      expect(values['theme'], 'dark');
      expect(values['locale'], 'en');
    },
  );

  test('la caché que llega tarde no pisa un cambio ya hecho', () async {
    final cache = ReadCache.memory();
    await cache.putJson(uiPrefsCacheKey(1), {
      'values': {'theme': 'light', 'locale': 'en'},
    });
    final load = Completer<Map<String, Object?>>();
    final repo = _GatedRepo(() => load.future, (patch) async => patch);
    final c = _container(userId: 1, repo: repo, cache: cache);
    c.read(uiPreferencesProvider);
    await c.read(uiPreferencesProvider.notifier).set('theme', 'dark');
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(c.read(uiPreferencesProvider).values['theme'], 'dark');
    expect(c.read(uiPreferencesProvider).values['locale'], 'en');
    load.complete({});
    await _settle();
    expect(c.read(uiPreferencesProvider).values['theme'], 'dark');
  });

  test(
    'una carga de la cuenta anterior no escribe tras cambiar y volver',
    () async {
      final firstLoad = Completer<Map<String, Object?>>();
      var calls = 0;
      final repo = _GatedRepo(() {
        calls++;
        return calls == 1 ? firstLoad.future : Future.value({'theme': 'light'});
      }, (patch) async => patch);
      final c = _container(userId: 1, repo: repo, cache: ReadCache.memory());
      c.read(uiPreferencesProvider);
      await _settle();

      // Cuenta 2 y de vuelta a la 1 antes de que llegue la primera carga.
      _currentUser = 2;
      c.invalidate(sessionProvider);
      c.read(uiPreferencesProvider);
      await _settle();
      _currentUser = 1;
      c.invalidate(sessionProvider);
      c.read(uiPreferencesProvider);
      await _settle();
      firstLoad.complete({'theme': 'dark'});
      await _settle();
      expect(c.read(uiPreferencesProvider).values['theme'], 'light');
    },
  );
}
