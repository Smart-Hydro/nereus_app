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
import 'package:nereus_app/features/fichas/domain/levantamiento_pdf.dart';
import 'package:nereus_app/features/fichas/domain/levantamiento_xlsx.dart';

/// Arma el PDF del levantamiento con lo que está guardado y lo descarga.
Future<void> downloadLevantamientoPdf(
  BuildContext context,
  WidgetRef ref, {
  required String surveyId,
  String? opportunityTitle,
  bool excel = false,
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
    final answers = latest?.answers ?? const <String, Object?>{};
    final images = <String, Uint8List>{};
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
      showFriendlyOk(
        context,
        latest == null
            ? 'Archivo descargado. Aún no hay respuestas guardadas.'
            : excel
            ? 'Excel del levantamiento descargado.'
            : 'PDF del levantamiento descargado.',
      );
    }
  } on Object catch (error) {
    if (context.mounted) showFriendlyError(context, error);
  }
}

/// Menú "Descargar" del levantamiento: PDF o Excel.
class LevantamientoPdfButton extends ConsumerWidget {
  const LevantamientoPdfButton({
    super.key,
    required this.surveyId,
    this.opportunityTitle,
  });

  final String surveyId;
  final String? opportunityTitle;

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
