import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/crm/domain/quote_file.dart';
import 'package:nereus_app/features/fichas/domain/ficha_mapping.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/domain/kilde_form.dart';
import 'package:nereus_app/features/fichas/domain/levantamiento_pdf.dart';
import 'package:nereus_app/features/fichas/domain/levantamiento_xlsx.dart';

/// Arma el PDF del levantamiento con lo que está guardado y lo descarga.
Future<void> downloadLevantamientoPdf(
  BuildContext context,
  WidgetRef ref, {
  required String surveyId,
  String? opportunityTitle,
  bool excel = false,
  bool unsaved = false,
}) async {
  try {
    final repo = ref.read(levantamientoRepositoryProvider);
    final survey = await repo.retrieve(surveyId);
    final responses = [...await repo.responses(surveyId: surveyId)]
      ..sort(
        (a, b) => (a.createdAt ?? DateTime(0)).compareTo(
          b.createdAt ?? DateTime(0),
        ),
      );
    final latest = responses.lastOrNull;
    // Los archivos subidos en las preguntas de evidencia de la primera versión
    // pasan al espacio libre «evidencias», para que salgan en el informe.
    final answers = <String, Object?>{...?latest?.answers};
    if (survey.questions.any((q) => q.id == 'evidencias')) {
      final merged = mergedEvidenceUrls(answers);
      if (merged.isNotEmpty) answers['evidencias'] = merged;
    }
    final images = <String, Uint8List>{};
    var failed = 0;
    for (final q
        in excel ? const <LevantamientoQuestion>[] : survey.questions) {
      if (q.type != LevantamientoQuestionType.image &&
          q.type != LevantamientoQuestionType.file) {
        continue;
      }
      for (final url in fileAnswerUrls(answers[q.id])) {
        if (!isImageName(fileNameOfUrl(url))) continue;
        try {
          images[url] = Uint8List.fromList(await repo.downloadAttachment(url));
        } on Object {
          // Una imagen que no baja no impide el PDF: queda solo el nombre.
          failed += 1;
        }
      }
    }
    final Uint8List bytes;
    if (excel) {
      bytes = levantamientoToXlsx(
        survey: survey,
        answers: answers,
        contact: latest?.contact,
        opportunityTitle: opportunityTitle,
        savedAt: latest?.createdAt,
      );
    } else {
      bytes = await levantamientoToPdf(
        survey: survey,
        answers: answers,
        images: images,
        contact: latest?.contact,
        opportunityTitle: opportunityTitle,
        savedAt: latest?.createdAt,
      );
    }
    final base = slugify(survey.title);
    final ext = excel ? 'xlsx' : 'pdf';
    final name = '${base.isEmpty ? 'levantamiento' : base}.$ext';
    if (kIsWeb) {
      saveQuoteBytes(
        filename: name,
        bytes: bytes,
        mime: excel
            ? 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
            : 'application/pdf',
      );
    } else {
      await FilePicker.platform.saveFile(fileName: name, bytes: bytes);
    }
    if (context.mounted) {
      final warning = unsaved
          ? ' Hay cambios sin guardar: el informe incluye solo lo guardado.'
          : '';
      showFriendlyOk(
        context,
        '${_doneMessage(latest != null, excel, failed)}$warning',
      );
    }
  } on Object catch (error) {
    if (context.mounted) showFriendlyError(context, error);
  }
}

String _doneMessage(bool saved, bool excel, int failed) => !saved
    ? 'Archivo descargado. Aún no hay respuestas guardadas.'
    : excel
    ? 'Excel del levantamiento descargado.'
    : failed > 0
    ? 'PDF descargado. No pudimos cargar $failed '
          'imagen${failed == 1 ? '' : 'es'}: salen solo con su nombre.'
    : 'PDF del levantamiento descargado.';

/// Menú "Descargar" del levantamiento: PDF o Excel.
class LevantamientoPdfButton extends ConsumerWidget {
  const LevantamientoPdfButton({
    super.key,
    required this.surveyId,
    this.opportunityTitle,
    this.unsaved = false,
  });

  final String surveyId;
  final String? opportunityTitle;

  /// Hay respuestas o archivos sin guardar: el informe usa lo guardado.
  final bool unsaved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<bool>(
      tooltip: 'Descargar el levantamiento',
      onSelected: (excel) => downloadLevantamientoPdf(
        context,
        ref,
        surveyId: surveyId,
        opportunityTitle: opportunityTitle,
        excel: excel,
        unsaved: unsaved,
      ),
      itemBuilder: (_) => const [
        PopupMenuItem(
          value: false,
          child: ListTile(
            dense: true,
            leading: Icon(LucideIcons.fileText, size: 18),
            title: Text('PDF'),
          ),
        ),
        PopupMenuItem(
          value: true,
          child: ListTile(
            dense: true,
            leading: Icon(LucideIcons.fileSpreadsheet, size: 18),
            title: Text('Excel'),
          ),
        ),
      ],
      child: IgnorePointer(
        child: OutlinedButton.icon(
          onPressed: () {},
          icon: const Icon(LucideIcons.download, size: 16),
          label: const Text('Descargar'),
        ),
      ),
    );
  }
}
