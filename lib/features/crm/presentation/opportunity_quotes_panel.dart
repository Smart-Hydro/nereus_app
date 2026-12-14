import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/domain/quote_share.dart';
import 'package:nereus_app/features/crm/presentation/kilde_flow.dart';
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
          Row(
            children: [
              Expanded(child: Text('Cotización', style: text.titleLarge)),
              if (canWrite)
                TextButton(
                  onPressed: () =>
                      showQuoteCreateDialog(context, ref, deal: deal),
                  child: const Text('Crear cotización'),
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
                  'v${quote.version}',
                  if (quote.status.isNotEmpty) quoteStatusLabel(quote.status),
                  clp(quote.total),
                ].join(' · '),
              ),
              trailing: Wrap(
                children: [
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
