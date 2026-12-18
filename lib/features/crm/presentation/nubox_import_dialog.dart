import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/core/widgets/form_fields.dart';
import 'package:nereus_app/features/catalog/providers/journey_providers.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/domain/nubox_import.dart';
import 'package:nereus_app/features/crm/presentation/kilde_flow.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';
import 'package:nereus_app/features/customers/domain/client_models.dart';

part 'nubox_import_review.dart';
part 'nubox_import_widgets.dart';

typedef NuboxPdfPicker = Future<NuboxPdf?> Function();

Future<NuboxPdf?> pickNuboxPdf() async {
  final picked = await FilePicker.platform.pickFiles(
    withData: true,
    type: FileType.custom,
    allowedExtensions: const ['pdf'],
  );
  final file = picked?.files.singleOrNull;
  final bytes = file?.bytes;
  if (file == null || bytes == null) return null;
  return NuboxPdf(name: file.name.trim(), bytes: bytes);
}

/// Los tests cambian el selector de archivos por uno sin diálogo nativo.
final nuboxPdfPickerProvider = Provider<NuboxPdfPicker>((ref) => pickNuboxPdf);

/// Subir PDF → vista previa → revisión editable → guardar.
Future<void> startNuboxImport(
  BuildContext context,
  WidgetRef ref, {
  OpportunityItem? deal,
}) async {
  final NuboxPdf? file;
  try {
    file = await ref.read(nuboxPdfPickerProvider)();
  } on Object catch (error) {
    if (context.mounted) showFriendlyError(context, error);
    return;
  }
  if (file == null || !context.mounted) return;
  final problem = nuboxPdfProblem(file);
  if (problem != null) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(problem)));
    return;
  }

  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: false,
    builder: (_) => const _ReadingPdf(),
  ).ignore();
  NuboxPreview? preview;
  Object? failure;
  try {
    preview = await ref.read(crmRepositoryProvider).nuboxPreview(file);
  } on Object catch (error) {
    failure = error;
  } finally {
    navigator.pop();
  }
  if (!context.mounted) return;
  if (preview == null) {
    showFriendlyError(context, failure ?? 'Error');
    return;
  }

  final saved = await showEntitySheet<KildeQuote>(
    context: context,
    title: 'Revisar cotización de Nubox',
    maxWidth: 760,
    child: NuboxImportReview(deal: deal, file: file, preview: preview),
  );
  if (saved == null || !context.mounted) return;
  if (deal != null) {
    ref.invalidate(opportunityQuotesProvider(deal.id));
    ref.invalidate(opportunityDetailProvider(deal.id));
  }
  ref.invalidate(kildeQuotesProvider);
  await showDialog<void>(
    context: context,
    builder: (context) => _SavedDialog(quote: saved),
  );
}

class _ReadingPdf extends StatelessWidget {
  const _ReadingPdf();

  @override
  Widget build(BuildContext context) {
    return const Dialog(
      child: Padding(
        padding: EdgeInsets.all(NereusTokens.spaceLg),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: NereusTokens.spaceMd),
            Text('Leyendo el PDF de Nubox…'),
          ],
        ),
      ),
    );
  }
}

class _SavedDialog extends StatelessWidget {
  const _SavedDialog({required this.quote});

  final KildeQuote quote;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Cotización guardada'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              quote.number,
              if ((quote.externalNumber ?? '').isNotEmpty)
                'Nubox N° ${quote.externalNumber}',
            ].join(' · '),
          ),
          const SizedBox(height: 4),
          Text(
            [
              if (quote.status.isNotEmpty) quoteStatusLabel(quote.status),
              NereusFormat.clp(quote.total),
            ].join(' · '),
          ),
          if (quote.discountStatus == 'pending') ...[
            const SizedBox(height: 8),
            const Text(
              'Trae descuento: el Líder tiene que aprobarlo antes de aceptar.',
            ),
          ],
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Listo'),
        ),
      ],
    );
  }
}
