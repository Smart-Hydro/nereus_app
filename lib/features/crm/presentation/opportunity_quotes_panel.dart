import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/domain/quote_share.dart';
import 'package:nereus_app/features/crm/domain/quote_file.dart';
import 'package:nereus_app/features/crm/presentation/kilde_flow.dart';
import 'package:nereus_app/features/crm/presentation/nubox_import_dialog.dart';
import 'package:nereus_app/features/crm/presentation/quote_create_dialog.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';

class OpportunityQuotesPanel extends ConsumerWidget {
  const OpportunityQuotesPanel({
    required this.deal,
    required this.canWrite,
    super.key,
  });

  final OpportunityItem deal;
  final bool canWrite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quotes = ref.watch(opportunityQuotesProvider(deal.id));
    final demo = ref.watch(dataModeProvider) == NereusDataMode.fixture;
    final rows = quotes.value ?? const <KildeQuote>[];
    final text = Theme.of(context).textTheme;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text('Cotización', style: text.titleLarge),
              Wrap(
                spacing: 4,
                children: [
                  if (canWrite)
                    TextButton(
                      onPressed: () =>
                          showQuoteCreateDialog(context, ref, deal: deal),
                      child: const Text('Crear cotización'),
                    ),
                  // Sin restricción de rol por ahora: todos pueden subir el PDF.
                  TextButton.icon(
                    onPressed: () => startNuboxImport(context, ref, deal: deal),
                    icon: const Icon(Icons.upload_file, size: 18),
                    label: const Text('Subir cotización (PDF)'),
                  ),
                ],
              ),
            ],
          ),
          if (quotes.isLoading) const LinearProgressIndicator(),
          if (quotes.hasError)
            Text(userFacingErrorMessage(quotes.error ?? 'Error'))
          else if (!quotes.isLoading && rows.isEmpty)
            const Text('Todavía no hay cotizaciones de esta oportunidad.'),
          for (final quote in rows)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(quote.number),
              subtitle: Text(
                [
                  if (quote.isNubox) 'Nubox N° ${quote.externalNumber ?? '—'}',
                  'v${quote.version}',
                  if (quote.status.isNotEmpty) quoteStatusLabel(quote.status),
                  clp(quote.total),
                ].join(' · '),
              ),
              trailing: Wrap(
                children: [
                  if (quote.isNubox)
                    IconButton(
                      tooltip: 'PDF de Nubox',
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      onPressed: () => _downloadNubox(context, ref, quote),
                    ),
                  IconButton(
                    tooltip: 'Copiar enlace',
                    icon: const Icon(Icons.link, size: 18),
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(
                          text: quoteShareUrl(quote.id, demo: demo),
                        ),
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Enlace copiado')),
                      );
                    },
                  ),
                  IconButton(
                    tooltip: 'Ver cotización',
                    icon: const Icon(Icons.open_in_new, size: 18),
                    onPressed: () =>
                        context.go(quoteSharePath(quote.id, demo: demo)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> _downloadNubox(
  BuildContext context,
  WidgetRef ref,
  KildeQuote quote,
) async {
  try {
    final bytes = await ref.read(crmRepositoryProvider).externalPdf(quote.id);
    saveQuoteBytes(
      filename: 'nubox_${quote.externalNumber ?? quote.id}.pdf',
      bytes: bytes,
      mime: 'application/pdf',
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('PDF de Nubox descargado.')));
  } on Object catch (error) {
    if (context.mounted) showFriendlyError(context, error);
  }
}
