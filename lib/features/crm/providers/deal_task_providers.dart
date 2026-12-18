import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

/// Tipos de tarea (base y propios) con su valor y puntos.
final taskTypesProvider = FutureProvider.autoDispose<List<TaskTypeItem>>(
  (ref) => ref.watch(crmRepositoryProvider).taskTypes(),
);

/// Archivos de evidencia de una tarea.
final taskFilesProvider = FutureProvider.autoDispose
    .family<List<TaskFileItem>, String>(
      (ref, id) => ref.watch(crmRepositoryProvider).activityFiles(id),
    );
