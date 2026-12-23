import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/cache/read_cache.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/features/auth/domain/session_models.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/preferences/ui_prefs_pending_store.dart';
import 'package:nereus_app/features/preferences/ui_preferences_provider.dart';
import 'package:nereus_app/features/preferences/ui_preferences_repository.dart';

/// Servidor con una cuenta: se puede caer (saves fallan) y se cuentan los intentos.
class _Server {
  Map<String, Object?> values = {};
  bool down = false;
  int saveCalls = 0;
}

class _Repo extends UiPreferencesRepository {
  _Repo(this.server) : super(dio: Dio());
  final _Server server;

  @override
  Future<Map<String, Object?>> load() async {
    if (server.down) throw StateError('sin red');
    return Map<String, Object?>.from(server.values);
  }

  @override
  Future<Map<String, Object?>> save(Map<String, Object?> patch) async {
    server.saveCalls++;
    if (server.down) throw StateError('sin red');
    return server.values = {...server.values, ...patch};
  }
}

class _User extends Session {
  @override
  AuthSession build() => const AuthSession(
    token: 't',
    branchId: '1',
    user: SessionUser(id: 7, email: 'ana@nereus.test'),
  );
}

ProviderContainer _browser(
  _Server server,
  ReadCache cache,
  Map<int, Map<String, Object?>> pendingBox,
) {
  final c = ProviderContainer(
    overrides: [
      sessionProvider.overrideWith(_User.new),
      readCacheProvider.overrideWithValue(cache),
      uiPreferencesRepositoryProvider.overrideWithValue(_Repo(server)),
      uiPrefsPendingStoreProvider.overrideWithValue(
        MemoryPendingStore(pendingBox),
      ),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  test('un guardado caído no se presenta como sincronizado', () async {
    final server = _Server()..down = true;
    final cache = ReadCache.memory();
    final box = <int, Map<String, Object?>>{};
    final c = _browser(server, cache, box);
    c.read(uiPreferencesProvider);
    await _settle();

    final saved = await c
        .read(uiPreferencesProvider.notifier)
        .set('theme', 'dark');
    expect(saved, isFalse);
    expect(c.read(uiPrefsPendingSyncProvider), isTrue);
    // Se aplica en la sesión y queda en caché, pero la API no lo tiene.
    expect(c.read(uiPreferencesProvider).string('theme'), 'dark');
    expect(server.values, isEmpty);
    expect(box[7], {'theme': 'dark'});
  });

  test(
    'al volver a cargar con la API arriba el pendiente se envía y se limpia',
    () async {
      final server = _Server()..down = true;
      final cache = ReadCache.memory();
      final box = <int, Map<String, Object?>>{};
      final first = _browser(server, cache, box);
      first.read(uiPreferencesProvider);
      await _settle();
      await first.read(uiPreferencesProvider.notifier).set('theme', 'dark');

      server.down = false;
      final again = _browser(server, cache, box);
      again.read(uiPreferencesProvider);
      await _settle();
      expect(server.values['theme'], 'dark');
      expect(again.read(uiPrefsPendingSyncProvider), isFalse);
      expect(box[7], isNull);
    },
  );

  test(
    'si la API sigue caída el reintento es de un intento por carga',
    () async {
      final server = _Server()..down = true;
      final cache = ReadCache.memory();
      final box = <int, Map<String, Object?>>{};
      final first = _browser(server, cache, box);
      first.read(uiPreferencesProvider);
      await _settle();
      await first.read(uiPreferencesProvider.notifier).set('theme', 'dark');
      final callsBefore = server.saveCalls;

      final again = _browser(server, cache, box);
      again.read(uiPreferencesProvider);
      await _settle();
      expect(server.saveCalls, callsBefore);
      expect(again.read(uiPrefsPendingSyncProvider), isTrue);
      expect(again.read(uiPreferencesProvider).string('theme'), 'dark');
    },
  );

  test('un pendiente gana sobre el valor remoto anterior y se envía', () async {
    final server = _Server()..values = {'theme': 'light', 'locale': 'en'};
    final cache = ReadCache.memory();
    final box = <int, Map<String, Object?>>{
      7: {'theme': 'dark'},
    };
    final c = _browser(server, cache, box);
    c.read(uiPreferencesProvider);
    await _settle();
    final values = c.read(uiPreferencesProvider).values;
    expect(values['theme'], 'dark');
    expect(values['locale'], 'en');
    expect(server.values['theme'], 'dark');
    expect(c.read(uiPrefsPendingSyncProvider), isFalse);
  });

  test(
    'guardar dos claves distintas, una caída y otra no, no pierde ninguna',
    () async {
      final server = _Server();
      final cache = ReadCache.memory();
      final box = <int, Map<String, Object?>>{};
      final c = _browser(server, cache, box);
      c.read(uiPreferencesProvider);
      await _settle();
      final notifier = c.read(uiPreferencesProvider.notifier);
      server.down = true;
      await notifier.set('theme', 'dark');
      server.down = false;
      await notifier.set('effects', 'off');
      expect(c.read(uiPrefsPendingSyncProvider), isTrue);
      expect(server.values, {'effects': 'off'});

      server.down = false;
      final again = _browser(server, cache, box);
      again.read(uiPreferencesProvider);
      await _settle();
      expect(server.values, {'effects': 'off', 'theme': 'dark'});
    },
  );
}
