import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/theme/kilde_icons.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/domain/quote_share.dart';
import 'package:nereus_app/features/crm/domain/quote_summary.dart';
import 'package:nereus_app/features/crm/presentation/quote_status_chip.dart';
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
    final ink = NereusTokens.text(context);
    final muted = ink.withValues(alpha: 0.7);
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(KildeIcons.quote, size: 20, color: ink),
                  const SizedBox(width: 8),
                  Text('Cotización', style: text.titleLarge),
                  if (rows.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Text(
                      '${rows.length}',
                      style: TextStyle(
                        color: muted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (canWrite)
                    FilledButton.tonalIcon(
                      onPressed: () =>
                          showQuoteCreateDialog(context, ref, deal: deal),
                      icon: const Icon(KildeIcons.newQuote, size: 16),
                      label: const Text('Crear cotización'),
                    ),
                  // Sin restricción de rol por ahora: todos pueden subir el PDF.
                  OutlinedButton.icon(
                    onPressed: () => startNuboxImport(context, ref, deal: deal),
                    icon: const Icon(KildeIcons.pdf, size: 16),
                    label: const Text('Subir cotización (PDF)'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (quotes.isLoading) const LinearProgressIndicator(),
          if (quotes.hasError)
            Text(userFacingErrorMessage(quotes.error ?? 'Error'))
          else if (!quotes.isLoading && rows.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: NereusTokens.hairline(context)),
              ),
              child: Text(
                'Todavía no hay cotizaciones de esta oportunidad. '
                'Crea una o sube el PDF que ya tengas.',
                style: TextStyle(color: muted, height: 1.4),
              ),
            ),
          for (final quote in rows)
            _QuoteRow(
              quote: quote,
              onNubox: quote.isNubox
                  ? () => _downloadNubox(context, ref, quote)
                  : null,
              onCopy: () async {
                await Clipboard.setData(
                  ClipboardData(text: quoteShareUrl(quote.id, demo: demo)),
                );
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Enlace copiado')),
                );
              },
              onOpen: () => context.go(quoteSharePath(quote.id, demo: demo)),
            ),
        ],
      ),
    );
  }
}

class _QuoteRow extends StatelessWidget {
  const _QuoteRow({
    required this.quote,
    required this.onCopy,
    required this.onOpen,
    this.onNubox,
  });

  final KildeQuote quote;
  final VoidCallback onCopy;
  final VoidCallback onOpen;
  final VoidCallback? onNubox;

  @override
  Widget build(BuildContext context) {
    final ink = NereusTokens.text(context);
    final muted = ink.withValues(alpha: 0.7);
    final expired = quoteExpiredNow(quote);
    final facts = [
      if (quote.isNubox) 'Nubox N° ${quote.externalNumber ?? '—'}',
      'v${quote.version}',
      if (quote.validUntil != null)
        '${expired ? 'venció' : 'vigente hasta'} '
            '${NereusFormat.date(quote.validUntil)}',
      if (quote.poNumber != null) 'OC ${quote.poNumber}',
    ];
    final amount = Text(
      clp(quote.total),
      style: TextStyle(color: ink, fontSize: 16, fontWeight: FontWeight.w800),
    );
    final actions = [
      if (onNubox != null)
        IconButton(
          tooltip: 'PDF de Nubox',
          icon: const Icon(KildeIcons.pdf, size: 18),
          onPressed: onNubox,
        ),
      IconButton(
        tooltip: 'Copiar enlace',
        icon: const Icon(KildeIcons.link, size: 18),
        onPressed: onCopy,
      ),
      IconButton(
        tooltip: 'Ver cotización',
        icon: const Icon(Icons.open_in_new, size: 18),
        onPressed: onOpen,
      ),
    ];
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              quote.number,
              style: TextStyle(
                color: ink,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            QuoteStatusChip(status: quote.status, expired: expired),
          ],
        ),
        const SizedBox(height: 4),
        Text(facts.join(' · '), style: TextStyle(color: muted, fontSize: 12.5)),
      ],
    );
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: NereusTokens.hairline(context)),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          // En celular el monto y las acciones bajan: el número no se parte.
          if (box.maxWidth < 520) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                info,
                const SizedBox(height: 6),
                Row(
                  children: [
                    amount,
                    const Spacer(),
                    ...actions,
                  ],
                ),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: info),
              amount,
              const SizedBox(width: 4),
              ...actions,
            ],
          );
        },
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
