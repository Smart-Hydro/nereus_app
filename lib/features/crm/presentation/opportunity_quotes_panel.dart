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
import 'package:nereus_app/features/crm/presentation/deal_to_quote.dart';
import 'package:nereus_app/features/crm/presentation/quote_create_dialog.dart';
import 'package:nereus_app/features/fichas/providers/fichas_provider.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';
import 'package:nereus_app/features/crm/presentation/client_po_dialog.dart';
import 'package:nereus_app/features/crm/presentation/quote_new_version_dialog.dart';
import 'package:nereus_app/features/crm/providers/crm_refresh.dart';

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
    final surveys = ref.watch(levantamientosProvider).value ?? const [];
    final survey = completedSurveyOf(deal, surveys);
    final blocked = surveyMissing(deal, surveys);
    final rows = quotes.value ?? const <KildeQuote>[];
    final text = Theme.of(context).textTheme;
    final ink = NereusTokens.text(context);
    final muted = ink.withValues(alpha: 0.7);
    final tone = NereusTokens.readable(context, NereusTokens.hydroBlue);
    final latest = rows.isEmpty ? null : rows.first;
    final accepted = rows.where((q) => q.status == 'accepted').length;
    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (canWrite)
          Tooltip(
            message: blocked ? noSurveyMessageFor(deal, surveys) : '',
            child: FilledButton.icon(
              onPressed: blocked
                  ? () => showNoSurveyDialog(
                      context,
                      deal: deal,
                      surveys: surveys,
                    )
                  : () => showQuoteCreateDialog(
                      context,
                      ref,
                      deal: deal,
                      survey: survey,
                    ),
              icon: const Icon(KildeIcons.newQuote, size: 16),
              label: const Text('Crear cotización'),
            ),
          ),
        // Sin restricción de rol por ahora: todos pueden subir el PDF.
        OutlinedButton.icon(
          onPressed: blocked
              ? () => showNoSurveyDialog(context, deal: deal, surveys: surveys)
              : () => startNuboxImport(context, ref, deal: deal),
          icon: const Icon(KildeIcons.pdf, size: 16),
          label: const Text('Subir cotización (PDF)'),
        ),
      ],
    );
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: tone.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(KildeIcons.quote, size: 20, color: tone),
                  ),
                  const SizedBox(width: 10),
                  Text('Cotizaciones', style: text.titleLarge),
                  if (rows.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: tone.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${rows.length}',
                        style: TextStyle(
                          color: tone,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              actions,
            ],
          ),
          if (latest != null) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _QuoteStat(
                  label: 'Última cotización',
                  value: clp(latest.total),
                  accent: tone,
                ),
                _QuoteStat(
                  label: 'Aceptadas',
                  value: '$accepted de ${rows.length}',
                  accent: NereusTokens.emerald,
                ),
                if (latest.validUntil != null)
                  _QuoteStat(
                    label: quoteExpiredNow(latest) ? 'Venció' : 'Vigente hasta',
                    value: NereusFormat.date(latest.validUntil),
                    accent: quoteExpiredNow(latest)
                        ? NereusTokens.status(context, NereusTokens.danger)
                        : NereusTokens.amber,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          if (quotes.isLoading) const LinearProgressIndicator(),
          if (quotes.hasError)
            Text(userFacingErrorMessage(quotes.error ?? 'Error'))
          else if (!quotes.isLoading && rows.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
              decoration: BoxDecoration(
                color: tone.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: tone.withValues(alpha: 0.2)),
              ),
              child: Column(
                children: [
                  Icon(KildeIcons.quote, size: 30, color: tone),
                  const SizedBox(height: 8),
                  Text(
                    'Aún no hay cotizaciones',
                    style: text.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Crea una nueva o sube el PDF que ya tengas.',
                    style: TextStyle(color: muted),
                  ),
                ],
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
              onPo:
                  canWrite &&
                      canRegisterClientPo(quote.status) &&
                      quote.poNumber == null
                  ? () => _registerPo(context, ref, quote)
                  : null,
              onStatus: canWrite
                  ? (action) => _changeStatus(context, ref, quote, action)
                  : null,
            ),
        ],
      ),
    );
  }
}

class _QuoteStat extends StatelessWidget {
  const _QuoteStat({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final muted = NereusTokens.text(context).withValues(alpha: 0.65);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 10.5,
              letterSpacing: 0.7,
              fontWeight: FontWeight.w600,
              color: muted,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: NereusTokens.readable(context, accent),
            ),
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
    this.onStatus,
    this.onPo,
  });

  final KildeQuote quote;
  final VoidCallback onCopy;
  final VoidCallback onOpen;
  final VoidCallback? onNubox;
  final void Function(String action)? onStatus;
  final VoidCallback? onPo;

  @override
  Widget build(BuildContext context) {
    final ink = NereusTokens.text(context);
    final muted = ink.withValues(alpha: 0.7);
    final expired = quoteExpiredNow(quote);
    final facts = <(IconData, String)>[
      if (quote.isNubox)
        (KildeIcons.pdf, 'Nubox N° ${quote.externalNumber ?? '—'}'),
      (Icons.layers_outlined, 'v${quote.version}'),
      if (quote.validUntil != null)
        (
          KildeIcons.calendar,
          '${expired ? 'Venció' : 'Vigente hasta'} '
              '${NereusFormat.date(quote.validUntil)}',
        ),
      if (quote.poNumber != null)
        (Icons.receipt_long_outlined, 'OC ${quote.poNumber}'),
    ];
    final amount = Text(
      clp(quote.total),
      style: TextStyle(
        color: NereusTokens.readable(context, NereusTokens.hydroBlue),
        fontSize: 19,
        fontWeight: FontWeight.w800,
      ),
    );
    final statusActions = onStatus == null
        ? const <(String, String, IconData)>[]
        : _statusActions(quote);
    final actions = [
      if (onPo != null)
        Padding(
          padding: const EdgeInsets.only(right: 4),
          child: FilledButton.tonalIcon(
            onPressed: onPo,
            icon: const Icon(Icons.attach_file, size: 16),
            label: const Text('Adjuntar OC'),
          ),
        ),
      if (statusActions.isNotEmpty)
        PopupMenuButton<String>(
          tooltip: 'Cambiar estado',
          icon: const Icon(Icons.swap_horiz, size: 18),
          onSelected: onStatus,
          itemBuilder: (context) => [
            for (final (action, label, icon) in statusActions)
              PopupMenuItem<String>(
                value: action,
                child: Row(
                  children: [
                    Icon(icon, size: 18),
                    const SizedBox(width: 10),
                    Text(label),
                  ],
                ),
              ),
          ],
        ),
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
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            QuoteStatusChip(status: quote.status, expired: expired),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 14,
          runSpacing: 4,
          children: [
            for (final (icon, label) in facts)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 13, color: muted),
                  const SizedBox(width: 4),
                  Text(label, style: TextStyle(color: muted, fontSize: 12.5)),
                ],
              ),
          ],
        ),
      ],
    );
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        color: ink.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(12),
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
                const SizedBox(height: 8),
                Row(children: [amount, const Spacer(), ...actions]),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: info),
              amount,
              const SizedBox(width: 8),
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

/// Estados a los que se puede pasar una versión desde el estado actual.
/// Respetan la máquina de estados de la API: enviar sale de borrador y
/// aprobar, objetar o rechazar salen de enviada. «Borrador» crea una versión
/// nueva, porque la API no devuelve una cotización enviada a borrador.
List<(String, String, IconData)> _statusActions(KildeQuote quote) => [
  if (quote.status == 'draft')
    ('send', 'Marcar como enviada', Icons.send_outlined),
  if (quote.status == 'sent') ...[
    ('accept', 'Marcar como aprobada', Icons.check_circle_outline),
    ('object', 'Marcar como objetada', Icons.report_gmailerrorred_outlined),
    ('reject', 'Marcar como rechazada', Icons.cancel_outlined),
  ],
  if (!quote.immutable && quote.status != 'draft' && quote.status != 'rejected')
    ('draft', 'Nueva versión en borrador', Icons.edit_note),
];

/// Con la cotización aprobada, la orden de compra del cliente cierra la
/// venta: la oportunidad queda ganada y sigue la reunión técnico-comercial.
Future<void> _registerPo(
  BuildContext context,
  WidgetRef ref,
  KildeQuote quote,
) async {
  final input = await askClientPo(context);
  if (input == null || !context.mounted) return;
  try {
    await ref
        .read(crmRepositoryProvider)
        .registerClientPo(
          quotationId: quote.id,
          number: input.number,
          receivedOn: input.receivedOn,
          netAmount: input.netAmount,
          fileBytes: input.file?.bytes,
          filename: input.file?.name,
        );
    ref.invalidate(kildeQuotesProvider);
    ref.invalidate(opportunityQuotesProvider);
    refreshCrm(ref);
    final opportunityId = quote.opportunityId;
    if (opportunityId != null && opportunityId.isNotEmpty) {
      ref.invalidate(opportunityDetailProvider(opportunityId));
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'OC registrada. La oportunidad quedó ganada y pasa a la '
          'reunión técnico-comercial.',
        ),
      ),
    );
  } on Object catch (error) {
    if (context.mounted) showFriendlyError(context, error);
  }
}

Future<void> _changeStatus(
  BuildContext context,
  WidgetRef ref,
  KildeQuote quote,
  String action,
) async {
  try {
    final repo = ref.read(crmRepositoryProvider);
    switch (action) {
      case 'object' || 'reject':
        final isObject = action == 'object';
        final text = await _askReason(
          context,
          isObject ? 'Motivo de la objeción' : 'Motivo del rechazo',
        );
        if (text == null) return;
        await repo.quoteAction(quote.id, action, {
          isObject ? 'objection' : 'rejection_reason': text,
        });
      case 'draft':
        final draft = await askNewQuoteVersion(context, quote);
        if (draft == null || !context.mounted) return;
        await repo.saveQuotationVersion(
          id: quote.id,
          validUntil: draft.validUntil,
          total: draft.total,
          items: draft.items,
        );
        refreshCrm(ref);
      default:
        await repo.quoteAction(quote.id, action);
    }
    ref.invalidate(kildeQuotesProvider);
    ref.invalidate(opportunityQuotesProvider);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          action == 'draft' ? 'Versión nueva creada.' : 'Estado actualizado.',
        ),
      ),
    );
  } on Object catch (error) {
    if (context.mounted) showFriendlyError(context, error);
  }
}

Future<String?> _askReason(BuildContext context, String label) async {
  final text = await showDialog<String>(
    context: context,
    builder: (context) => _ReasonDialog(label: label),
  );
  final clean = text?.trim() ?? '';
  return clean.isEmpty ? null : clean;
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({required this.label});

  final String label;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.label),
    content: TextField(controller: _controller, maxLines: 3, autofocus: true),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _controller.text),
        child: const Text('Guardar'),
      ),
    ],
  );
}
