import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/debug/nereus_log.dart';
import 'package:nereus_app/core/polling/foreground_poll.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/fichas/domain/ensure_water_templates.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'fichas_provider.g.dart';

@Riverpod(retry: nereusNoRetry)
Future<void> waterTemplatesReady(Ref ref) async {
  try {
    final fichas = ref.watch(fichaRepositoryProvider);
    final levantamientos = ref.watch(levantamientoRepositoryProvider);
    var branchId = '';
    try {
      branchId = ref.watch(sessionProvider).value?.branchId ?? '';
    } on Object {
      branchId = '';
    }
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } on Object {
      prefs = null;
    }
    await ensureWaterTemplates(
      fichas: fichas,
      levantamientos: levantamientos,
      prefs: prefs,
      seedScope: branchId,
      // Sin sucursal resuelta no sembramos plantillas: esperamos a que la
      // sesión esté lista para no recrear una plantilla que el usuario borró.
      seedTemplates: prefs == null || branchId.isNotEmpty,
    );
  } on Object catch (error, stack) {
    nereusLog('waterTemplatesReady', error, stack);
  }
}

@Riverpod(retry: nereusNoRetry)
Future<List<FichaSection>> fichaSections(Ref ref) async {
  await ref.watch(waterTemplatesReadyProvider.future);
  return ref.watch(fichaRepositoryProvider).sections();
}

@Riverpod(retry: nereusNoRetry)
Future<List<FichaField>> fichaFields(Ref ref) async {
  await ref.watch(waterTemplatesReadyProvider.future);
  return ref.watch(fichaRepositoryProvider).fields();
}

@Riverpod(retry: nereusNoRetry)
Future<List<FichaField>> fichaFieldsForSection(
  Ref ref,
  String sectionId,
) async {
  await ref.watch(waterTemplatesReadyProvider.future);
  return ref.watch(fichaRepositoryProvider).fields(groupId: sectionId);
}

@Riverpod(retry: nereusNoRetry)
Future<List<FichaValue>> clientFichaValues(Ref ref, String clientId) {
  return ref.watch(fichaRepositoryProvider).valuesForClient(clientId);
}

/// Invalidate sections/fields after any mutation.
void invalidateFichaCache(WidgetRef ref) {
  ref.invalidate(fichaSectionsProvider);
  ref.invalidate(fichaFieldsProvider);
}

/// Las plantillas base se revisan al abrir. Sin señal (terreno) no se espera:
/// se sigue con lo que ya hay guardado en el teléfono.
Future<void> _templatesReady(Ref ref) async {
  final ready = ref.watch(waterTemplatesReadyProvider.future);
  if (ref.read(isOfflineProvider).value ?? false) return;
  await ready;
}

@Riverpod(retry: nereusNoRetry)
Future<List<LevantamientoTemplate>> levantamientoTemplates(Ref ref) async {
  await _templatesReady(ref);
  return ref.watch(levantamientoRepositoryProvider).templates();
}

@Riverpod(retry: nereusNoRetry)
Future<List<Levantamiento>> levantamientos(Ref ref) async {
  await _templatesReady(ref);
  return ref.watch(levantamientoRepositoryProvider).list();
}

@Riverpod(retry: nereusNoRetry)
Future<Levantamiento> levantamientoDetail(Ref ref, String id) {
  return ref.watch(levantamientoRepositoryProvider).retrieve(id);
}

final levantamientoRespuestasProvider =
    FutureProvider<List<LevantamientoRespuesta>>((ref) {
      return ref.watch(levantamientoRepositoryProvider).responses();
    });

@Riverpod(retry: nereusNoRetry)
Future<List<LevantamientoRespuesta>> clientLevantamientoRespuestas(
  Ref ref,
  String clientId,
) {
  return ref
      .watch(levantamientoRepositoryProvider)
      .responses(clientId: clientId);
}
