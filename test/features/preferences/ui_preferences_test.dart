import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/cache/read_cache.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/features/auth/domain/session_models.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/preferences/ui_preferences_provider.dart';
import 'package:nereus_app/features/preferences/ui_preferences_repository.dart';
import 'package:nereus_app/features/settings/providers/settings_controller.dart';
import 'package:dio/dio.dart';

/// Servidor falso: un diccionario por usuario, como la API real.
class _FakeServer {
  final Map<int, Map<String, Object?>> byUser = {};
  bool failSaves = false;
}

class _FakeRepo extends UiPreferencesRepository {
  _FakeRepo(this.server, this.userId) : super(dio: Dio());
  final _FakeServer server;
  final int userId;

  @override
  Future<Map<String, Object?>> load() async =>
      Map<String, Object?>.from(server.byUser[userId] ?? const {});

  @override
  Future<Map<String, Object?>> save(Map<String, Object?> patch) async {
    if (server.failSaves) throw StateError('sin red');
    final current = Map<String, Object?>.from(server.byUser[userId] ?? {});
    current.addAll(patch);
    server.byUser[userId] = current;
    return current;
  }
}

class _UserSession extends Session {
  _UserSession(this.userId);
  final int userId;

  @override
  AuthSession build() => AuthSession(
    token: 't',
    branchId: '1',
    user: SessionUser(id: userId, email: 'u$userId@nereus.test'),
  );
}

/// Una sesión de navegador: cuenta `userId`, con el servidor y la caché dados.
ProviderContainer _session({
  required int userId,
  required _FakeServer server,
  required ReadCache cache,
}) {
  final container = ProviderContainer(
    overrides: [
      sessionProvider.overrideWith(() => _UserSession(userId)),
      readCacheProvider.overrideWithValue(cache),
      uiPreferencesRepositoryProvider.overrideWithValue(
        _FakeRepo(server, userId),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  test('sin preferencia explícita el tema es claro', () async {
    final server = _FakeServer();
    final c = _session(userId: 1, server: server, cache: ReadCache.memory());
    c.read(uiPreferencesProvider);
    await _settle();
    expect(c.read(settingsProvider).themeMode, ThemeMode.light);
  });

  test('el tema guardado por la cuenta se respeta', () async {
    final server = _FakeServer()
      ..byUser[1] = {'theme': 'dark', 'locale': 'en', 'effects': 'off'};
    final c = _session(userId: 1, server: server, cache: ReadCache.memory());
    c.read(uiPreferencesProvider);
    await _settle();
    final s = c.read(settingsProvider);
    expect(s.themeMode, ThemeMode.dark);
    expect(s.locale.languageCode, 'en');
    expect(s.effects.name, 'off');
  });

  test('elegir "Sistema" queda guardado como elección explícita', () async {
    final server = _FakeServer();
    final c = _session(userId: 1, server: server, cache: ReadCache.memory());
    c.read(uiPreferencesProvider);
    await _settle();
    await c.read(settingsProvider.notifier).setTheme(ThemeMode.system);
    expect(server.byUser[1], {'theme': 'system'});
    expect(c.read(settingsProvider).themeMode, ThemeMode.system);
  });

  test('otra cuenta en el mismo navegador no hereda el tema oscuro', () async {
    final server = _FakeServer();
    final cache = ReadCache.memory(); // misma caché del navegador

    final ana = _session(userId: 1, server: server, cache: cache);
    ana.read(uiPreferencesProvider);
    await _settle();
    await ana.read(settingsProvider.notifier).setTheme(ThemeMode.dark);
    expect(ana.read(settingsProvider).themeMode, ThemeMode.dark);

    final beto = _session(userId: 2, server: server, cache: cache);
    beto.read(uiPreferencesProvider);
    await _settle();
    expect(beto.read(settingsProvider).themeMode, ThemeMode.light);
    expect(beto.read(uiPreferencesProvider).values, isEmpty);
  });

  test('la caché se guarda por usuario y no se mezcla', () async {
    final server = _FakeServer();
    final cache = ReadCache.memory();
    final ana = _session(userId: 1, server: server, cache: cache);
    ana.read(uiPreferencesProvider);
    await _settle();
    await ana.read(uiPreferencesProvider.notifier).set('locale', 'en');

    expect(await cache.getJson(uiPrefsCacheKey(1)), isNotNull);
    expect(await cache.getJson(uiPrefsCacheKey(2)), isNull);
  });

  test(
    'la elección sobrevive a salir y volver (nueva sesión, mismo servidor)',
    () async {
      final server = _FakeServer();
      final first = _session(
        userId: 1,
        server: server,
        cache: ReadCache.memory(),
      );
      first.read(uiPreferencesProvider);
      await _settle();
      await first.read(settingsProvider.notifier).setTheme(ThemeMode.dark);

      // Otro navegador o dispositivo: caché vacía, mismo usuario.
      final other = _session(
        userId: 1,
        server: server,
        cache: ReadCache.memory(),
      );
      other.read(uiPreferencesProvider);
      await _settle();
      expect(other.read(settingsProvider).themeMode, ThemeMode.dark);
    },
  );

  test(
    'si el guardado falla la preferencia sigue aplicada en la sesión',
    () async {
      final server = _FakeServer()..failSaves = true;
      final c = _session(userId: 1, server: server, cache: ReadCache.memory());
      c.read(uiPreferencesProvider);
      await _settle();
      final saved = await c.read(uiPreferencesProvider.notifier).set(
        'crm.prospectos.columns',
        ['converted', 'lost'],
      );
      expect(saved, isFalse);
      expect(
        c.read(uiPreferencesProvider).stringList('crm.prospectos.columns'),
        ['converted', 'lost'],
      );
      expect(server.byUser[1], isNull);
    },
  );

  test('sin sesión no se guarda nada', () async {
    final server = _FakeServer();
    final c = ProviderContainer(
      overrides: [
        sessionProvider.overrideWith(_NoUserSession.new),
        readCacheProvider.overrideWithValue(ReadCache.memory()),
        uiPreferencesRepositoryProvider.overrideWithValue(
          _FakeRepo(server, 0),
        ),
      ],
    );
    addTearDown(c.dispose);
    final saved = await c
        .read(uiPreferencesProvider.notifier)
        .set('theme', 'dark');
    expect(saved, isFalse);
    expect(server.byUser, isEmpty);
  });
}

class _NoUserSession extends Session {
  @override
  AuthSession build() => const AuthSession(token: 't', branchId: '1');
}
