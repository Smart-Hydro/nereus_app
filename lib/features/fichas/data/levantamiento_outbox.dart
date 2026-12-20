import 'dart:async';
import 'dart:convert';

import 'package:nereus_app/core/cache/read_cache.dart';

/// Prefijos de los ids que solo existen en el teléfono hasta que se envían.
const localResponsePrefix = 'local-';
const pendingFilePrefix = 'pending:';

bool isLocalResponseId(String id) => id.startsWith(localResponsePrefix);
bool isPendingFileUrl(String url) => url.startsWith(pendingFilePrefix);

/// Cola de lo que se hizo sin conexión y falta enviar: respuestas nuevas,
/// correcciones y archivos. Se guarda en el teléfono, así sobrevive si se
/// cierra la app o se queda sin batería.
class LevantamientoOutbox {
  LevantamientoOutbox(this._cache);

  static const _key = 'outbox/levantamientos';

  final ReadCache _cache;
  Future<void> _lock = Future.value();

  /// Serializa las operaciones: la cola se lee, se modifica y se guarda entera.
  Future<T> _run<T>(Future<T> Function(_State state) body) {
    final done = Completer<T>();
    _lock = _lock.then((_) async {
      try {
        final state = await _load();
        final result = await body(state);
        await _save(state);
        done.complete(result);
      } on Object catch (error, stack) {
        done.completeError(error, stack);
      }
    });
    return done.future;
  }

  Future<_State> _load() async {
    final json = await _cache.getJson(_key);
    return _State.fromJson(json ?? const {});
  }

  Future<void> _save(_State state) => _cache.putJson(_key, state.toJson());

  Future<List<Map<String, dynamic>>> items() =>
      _run((s) async => [for (final i in s.items) Map<String, dynamic>.of(i)]);

  Future<int> count() => _run((s) async => s.items.length);

  /// Ids reales de las respuestas que se crearon sin conexión.
  Future<Map<String, String>> resolvedIds() =>
      _run((s) async => Map<String, String>.of(s.ids));

  Future<String> enqueueUpload({
    required String surveyId,
    required String name,
    required List<int> bytes,
    String? clientId,
  }) {
    return _run((s) async {
      final id = '$pendingFilePrefix${s.next()}';
      s.items.add({
        'kind': 'upload',
        'id': id,
        'surveyId': surveyId,
        'name': name,
        'clientId': clientId,
        'data': base64Encode(bytes),
      });
      return id;
    });
  }

  Future<String> enqueueSubmit({
    required String surveyId,
    required Map<String, Object?> answers,
    String? clientId,
    String? contact,
  }) {
    return _run((s) async {
      final id = '$localResponsePrefix${s.next()}';
      s.items.add({
        'kind': 'submit',
        'id': id,
        'surveyId': surveyId,
        'answers': answers,
        'clientId': clientId,
        'contact': contact,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      });
      return id;
    });
  }

  /// Una corrección pendiente de la misma respuesta reemplaza a la anterior.
  /// Si la respuesta aún no se envió, se corrige la propia respuesta nueva.
  Future<void> enqueueUpdate({
    required String id,
    required Map<String, Object?> answers,
    String? clientId,
  }) {
    return _run((s) async {
      final resolved = s.ids[id] ?? id;
      final existing = s.items.where(
        (i) =>
            (i['kind'] == 'submit' && i['id'] == resolved) ||
            (i['kind'] == 'update' && i['id'] == resolved),
      );
      if (existing.isNotEmpty) {
        existing.first['answers'] = answers;
        existing.first.remove('error');
        return;
      }
      s.items.add({
        'kind': 'update',
        'id': resolved,
        'answers': answers,
        'clientId': clientId,
      });
    });
  }

  Future<void> remove(String id) =>
      _run((s) async => s.items.removeWhere((i) => i['id'] == id));

  Future<void> markError(String id, String message) {
    return _run((s) async {
      for (final i in s.items) {
        if (i['id'] == id) i['error'] = message;
      }
    });
  }

  Future<void> rememberUrl(String pending, String real) =>
      _run((s) async => s.urls[pending] = real);

  Future<void> rememberId(String local, String server) =>
      _run((s) async => s.ids[local] = server);

  Future<Map<String, String>> urls() =>
      _run((s) async => Map<String, String>.of(s.urls));

  Future<List<int>?> pendingBytes(String url) => _run((s) async {
    for (final i in s.items) {
      if (i['kind'] == 'upload' && i['id'] == url) {
        return base64Decode('${i['data']}');
      }
    }
    return null;
  });
}

/// Cambia cada archivo pendiente por su URL real dentro de las respuestas.
Object? rewritePendingUrls(Object? value, Map<String, String> urls) {
  if (value is String) return urls[value] ?? value;
  if (value is List) return [for (final v in value) rewritePendingUrls(v, urls)];
  if (value is Map) {
    return {
      for (final e in value.entries)
        e.key: rewritePendingUrls(e.value, urls),
    };
  }
  return value;
}

class _State {
  _State({
    required this.items,
    required this.urls,
    required this.ids,
    required this.seq,
  });

  factory _State.fromJson(Map<String, dynamic> json) {
    final raw = json['items'];
    return _State(
      items: [
        if (raw is List)
          for (final i in raw)
            if (i is Map) Map<String, dynamic>.from(i),
      ],
      urls: _strings(json['urls']),
      ids: _strings(json['ids']),
      seq: (json['seq'] as num?)?.toInt() ?? 0,
    );
  }

  static Map<String, String> _strings(Object? raw) => {
    if (raw is Map)
      for (final e in raw.entries) '${e.key}': '${e.value}',
  };

  final List<Map<String, dynamic>> items;
  final Map<String, String> urls;
  final Map<String, String> ids;
  int seq;

  String next() {
    seq += 1;
    return '${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}$seq';
  }

  Map<String, dynamic> toJson() => {
    'items': items,
    'urls': urls,
    'ids': ids,
    'seq': seq,
  };
}
