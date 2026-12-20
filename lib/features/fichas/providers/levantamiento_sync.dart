import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/features/fichas/providers/fichas_provider.dart';

/// Estado de lo que se llenó en terreno y falta enviar.
class LevantamientoSyncState {
  const LevantamientoSyncState({
    this.pending = 0,
    this.syncing = false,
    this.failed = 0,
  });

  /// Elementos guardados en el teléfono que esperan envío.
  final int pending;
  final bool syncing;

  /// De esos, los que el servidor rechazó en el último intento.
  final int failed;

  LevantamientoSyncState copyWith({int? pending, bool? syncing, int? failed}) =>
      LevantamientoSyncState(
        pending: pending ?? this.pending,
        syncing: syncing ?? this.syncing,
        failed: failed ?? this.failed,
      );
}

/// Envía lo guardado sin conexión apenas vuelve la señal, o cada un rato, y
/// deja bajados los levantamientos activos para llenarlos sin cobertura.
class LevantamientoSync extends Notifier<LevantamientoSyncState> {
  Timer? _timer;

  @override
  LevantamientoSyncState build() {
    ref.listen<AsyncValue<bool>>(isOfflineProvider, (previous, next) {
      final wasOffline = previous?.value ?? true;
      if (wasOffline && next.value == false) unawaited(sync());
    });
    ref.onDispose(() => _timer?.cancel());
    unawaited(Future<void>.microtask(_start));
    return const LevantamientoSyncState();
  }

  Future<void> _start() async {
    await refresh();
    await sync();
    unawaited(ref.read(levantamientoRepositoryProvider).prefetch());
  }

  /// Vuelve a contar los pendientes (tras guardar sin conexión).
  Future<void> refresh() async {
    final count = await ref.read(levantamientoRepositoryProvider).pendingCount();
    state = state.copyWith(pending: count);
    _retryLater();
  }

  /// Con señal débil el teléfono dice "conectado" pero no sale nada: mientras
  /// quede algo pendiente se vuelve a intentar cada tanto.
  void _retryLater() {
    _timer?.cancel();
    if (state.pending <= 0) return;
    _timer = Timer(const Duration(seconds: 45), () => unawaited(sync()));
  }

  Future<void> sync() async {
    if (state.syncing) return;
    final repo = ref.read(levantamientoRepositoryProvider);
    if (await repo.pendingCount() == 0) {
      state = state.copyWith(pending: 0, failed: 0);
      return;
    }
    state = state.copyWith(syncing: true);
    try {
      final report = await repo.syncPending(
        afterSubmit: (clientId, answers) async {
          if (clientId == null) return;
          await ref
              .read(fichaRepositoryProvider)
              .applyAnswers(clientId: clientId, answers: answers);
        },
      );
      state = LevantamientoSyncState(
        pending: report.pending,
        failed: report.failed,
      );
      _retryLater();
      if (report.sent > 0) {
        ref
          ..invalidate(levantamientosProvider)
          ..invalidate(levantamientoRespuestasProvider);
      }
    } on Object {
      state = state.copyWith(syncing: false);
    }
  }
}

final levantamientoSyncProvider =
    NotifierProvider<LevantamientoSync, LevantamientoSyncState>(
      LevantamientoSync.new,
    );
