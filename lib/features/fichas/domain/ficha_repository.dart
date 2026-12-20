import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/domain/water_templates.dart';

abstract class FichaRepository {
  Future<List<FichaSection>> sections();

  Future<FichaSection> createSection(WaterSectionSpec spec);

  Future<FichaSection> updateSection(String id, WaterSectionSpec spec);

  Future<void> deleteSection(String id);

  Future<List<FichaField>> fields({String? groupId});

  Future<FichaField> createField({
    required String groupId,
    required WaterFieldSpec spec,
  });

  Future<FichaField> updateField(String id, WaterFieldSpec spec);

  Future<void> deleteField(String id);

  Future<List<FichaValue>> valuesForClient(String clientId);

  Future<FichaValue> upsertValue({
    required String clientId,
    required String fieldId,
    required Object value,
    String? existingId,
  });

  Future<ApplyAnswersResult> applyAnswers({
    required String clientId,
    required Map<String, Object?> answers,
  });

  Future<PdfFichaTemplate> ensurePdfTemplate();

  Future<String> generatePdf({
    required String clientId,
    required String templateId,
  });
}

/// Resultado de enviar lo que quedó guardado sin conexión.
class SyncReport {
  const SyncReport({this.sent = 0, this.failed = 0, this.pending = 0});

  final int sent;

  /// Elementos que el servidor rechazó: quedan en el teléfono con su motivo.
  final int failed;

  /// Elementos que siguen esperando (sin conexión o con error).
  final int pending;
}

/// Se llama tras enviar una respuesta, para pasarla a la ficha del cliente.
typedef AfterSubmit =
    Future<void> Function(String? clientId, Map<String, Object?> answers);

abstract class LevantamientoRepository {
  /// Cuántas cosas esperan conexión para enviarse.
  Future<int> pendingCount() async => 0;

  /// Envía lo guardado sin conexión. Sin red no hace nada y no falla.
  Future<SyncReport> syncPending({AfterSubmit? afterSubmit}) async =>
      const SyncReport();

  /// Baja al teléfono los levantamientos activos para llenarlos sin señal.
  Future<void> prefetch() async {}

  /// Bytes de un archivo que todavía no se envió (miniatura sin conexión).
  Future<List<int>?> pendingFile(String url) async => null;

  Future<List<LevantamientoTemplate>> templates();

  Future<LevantamientoTemplate> createTemplate({
    required String name,
    required List<LevantamientoQuestion> questions,
    String? description,
  });

  Future<LevantamientoTemplate> saveTemplate({
    required String id,
    required String name,
    required List<LevantamientoQuestion> questions,
  });

  Future<void> deleteTemplate(String id);

  Future<List<Levantamiento>> list();

  Future<Levantamiento> retrieve(String id);

  Future<Levantamiento> bySlug(String slug);

  Future<Levantamiento> publish({
    required String title,
    required List<LevantamientoQuestion> questions,
    String? businessLineId,
    String? clientId,
    String? plantId,
  });

  Future<Levantamiento> save({
    required String id,
    required String title,
    required List<LevantamientoQuestion> questions,
  });

  Future<void> delete(String id);

  Future<LevantamientoRespuesta> submit({
    required String surveyId,
    required Map<String, Object?> answers,
    String? clientId,
    String? contact,
  });

  /// Corrige las respuestas ya guardadas en vez de crear otra respuesta.
  Future<LevantamientoRespuesta> updateResponse({
    required String id,
    required Map<String, Object?> answers,
    String? clientId,
  });

  /// Sube una imagen o archivo de evidencia; devuelve su URL y su nombre.
  Future<SurveyFile> uploadAttachment({
    required String surveyId,
    required String name,
    required List<int> bytes,
    String? clientId,
  });

  /// Bytes de un adjunto ya subido (para mostrarlo o incluirlo en el PDF).
  Future<List<int>> downloadAttachment(String url);

  Future<void> respondPublic({
    required String slug,
    required Map<String, Object?> answers,
  });

  Future<List<LevantamientoRespuesta>> responses({
    String? surveyId,
    String? clientId,
  });
}
