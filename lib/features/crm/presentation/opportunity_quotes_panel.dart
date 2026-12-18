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
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/domain/quote_actions.dart';
import 'package:nereus_app/features/crm/domain/quote_share.dart';
import 'package:nereus_app/features/crm/domain/quote_summary.dart';
import 'package:nereus_app/features/crm/presentation/quote_status_chip.dart';
import 'package:nereus_app/features/crm/domain/quote_file.dart';
import 'package:nereus_app/features/crm/presentation/kilde_flow.dart';
import 'package:nereus_app/features/crm/presentation/nubox_import_dialog.dart';
import 'package:nereus_app/features/crm/presentation/deal_to_tech_meeting.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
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
    final role = ref.watch(sessionProvider).value?.currentBranch?.roleCode;
    final stages = ref.watch(opportunityStagesProvider).value ?? const [];
    final tech = techMeetingStage(stages);
    final current = stages.where((st) => st.id == deal.stageId).firstOrNull;
    // El siguiente paso tras la OC: solo si la oportunidad aún no llegó.
    final techTarget =
        tech != null && current != null && current.order < tech.order
        ? tech
        : null;
    final rfis = ref.watch(kildeRfisProvider).value ?? const <KildeRfi>[];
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
              canWrite: canWrite,
              onPo: () => _registerPo(context, ref, quote),
              onPoFile: () => _uploadPoFile(context, ref, quote),
              onViewPo: () => _viewPo(context, ref, quote),
              onTech: techTarget == null
                  ? null
                  : () => _toTechMeeting(context, ref, deal, techTarget),
              statusItems: canWrite
                  ? [
                      for (final item in _plan(quote, role, rfis, deal.id))
                        item,
                    ]
                  : const [],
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
    this.statusItems = const [],
    this.canWrite = false,
    this.onPo,
    this.onPoFile,
    this.onViewPo,
    this.onTech,
  });

  final KildeQuote quote;
  final VoidCallback onCopy;
  final VoidCallback onOpen;
  final VoidCallback? onNubox;
  final void Function(QuoteAction action)? onStatus;
  final List<QuoteActionItem> statusItems;
  final bool canWrite;
  final VoidCallback? onPo;
  final VoidCallback? onPoFile;
  final VoidCallback? onViewPo;
  final VoidCallback? onTech;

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
      // En una aprobada la OC se ve en su franja de siguiente paso.
      if (quote.poNumber != null && quote.status != 'accepted')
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
        ? const <QuoteActionItem>[]
        : [
            for (final item in statusItems)
              if (_statusLabels.containsKey(item.action)) item,
          ];
    final actions = [
      if (statusActions.isNotEmpty)
        PopupMenuButton<QuoteAction>(
          tooltip: 'Cambiar estado',
          icon: const Icon(Icons.swap_horiz, size: 18),
          onSelected: onStatus,
          itemBuilder: (context) => [
            for (final item in statusActions)
              PopupMenuItem<QuoteAction>(
                value: item.action,
                enabled: item.enabled,
                child: Row(
                  children: [
                    Icon(_statusLabels[item.action]!.$2, size: 18),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_statusLabels[item.action]!.$1),
                          if (item.reason != null)
                            Text(
                              item.reason!,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                        ],
                      ),
                    ),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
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
          if (quote.status == 'accepted')
            _PoStrip(
              quote: quote,
              canWrite: canWrite,
              onAttach: onPo,
              onFile: onPoFile,
              onView: onViewPo,
              onTech: onTech,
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

/// Texto e ícono de cada acción de estado que ofrece el panel.
const _statusLabels = <QuoteAction, (String, IconData)>{
  QuoteAction.send: ('Marcar como enviada', Icons.send_outlined),
  QuoteAction.confirmReception: (
    'Confirmar recepción',
    Icons.mark_email_read_outlined,
  ),
  QuoteAction.accept: ('Marcar como aprobada', Icons.check_circle_outline),
  QuoteAction.object: (
    'Marcar como objetada',
    Icons.report_gmailerrorred_outlined,
  ),
  QuoteAction.reject: ('Marcar como rechazada', Icons.cancel_outlined),
  QuoteAction.edit: ('Editar (nueva versión en borrador)', Icons.edit_note),
  QuoteAction.newVersion: ('Nueva versión en borrador', Icons.edit_note),
  QuoteAction.approveDiscount: ('Aprobar descuento', Icons.verified_outlined),
  QuoteAction.rejectDiscount: ('Rechazar descuento', Icons.block_outlined),
};

/// Acciones válidas de la versión, con la misma regla que la pantalla de
/// Cotizaciones. El API sigue siendo quien rechaza una transición.
List<QuoteActionItem> _plan(
  KildeQuote quote,
  String? role,
  List<KildeRfi> rfis,
  String opportunityId,
) {
  final plan = planQuoteActions(
    quote,
    roleCode: role,
    blockingRfiOpen: rfis.any(
      (rfi) =>
          rfi.isOpen &&
          rfi.blocking &&
          (rfi.quotationId == quote.id || rfi.opportunityId == opportunityId),
    ),
  );
  return [?plan.primary, ...plan.more];
}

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
  QuoteAction action,
) async {
  try {
    final repo = ref.read(crmRepositoryProvider);
    var newVersion = false;
    switch (action) {
      case QuoteAction.object || QuoteAction.reject:
        final isObject = action == QuoteAction.object;
        final text = await _askReason(
          context,
          isObject ? 'Motivo de la objeción' : 'Motivo del rechazo',
        );
        if (text == null) return;
        await repo.quoteAction(
          quote.id,
          isObject ? 'object' : 'reject',
          {isObject ? 'objection' : 'rejection_reason': text},
        );
      case QuoteAction.edit || QuoteAction.newVersion:
        final draft = await askNewQuoteVersion(context, quote);
        if (draft == null || !context.mounted) return;
        await repo.saveQuotationVersion(
          id: quote.id,
          validUntil: draft.validUntil,
          total: draft.total,
          items: draft.items,
        );
        newVersion = true;
        refreshCrm(ref);
      case QuoteAction.registerPo:
        await _registerPo(context, ref, quote);
        return;
      case QuoteAction.send:
        await repo.quoteAction(quote.id, 'send');
      case QuoteAction.accept:
        await repo.quoteAction(quote.id, 'accept');
      case QuoteAction.confirmReception:
        await repo.quoteAction(quote.id, 'confirm_reception');
      case QuoteAction.approveDiscount:
        await repo.quoteAction(quote.id, 'approve_discount');
      case QuoteAction.rejectDiscount:
        await repo.quoteAction(quote.id, 'reject_discount');
    }
    ref.invalidate(kildeQuotesProvider);
    ref.invalidate(opportunityQuotesProvider);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          newVersion
              ? 'Versión nueva en borrador creada.'
              : 'Estado actualizado.',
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

/// Siguiente paso de una cotización aprobada: la OC del cliente, su archivo y
/// el paso a la reunión técnico-comercial, con un solo botón por momento.
class _PoStrip extends StatelessWidget {
  const _PoStrip({
    required this.quote,
    required this.canWrite,
    required this.onAttach,
    required this.onFile,
    required this.onView,
    required this.onTech,
  });

  final KildeQuote quote;
  final bool canWrite;
  final VoidCallback? onAttach;
  final VoidCallback? onFile;
  final VoidCallback? onView;
  final VoidCallback? onTech;

  @override
  Widget build(BuildContext context) {
    final hasPo = (quote.poNumber ?? '').isNotEmpty;
    final hasFile = (quote.poFile ?? '').isNotEmpty;
    final done = hasPo && hasFile;
    final color = done ? NereusTokens.emerald : NereusTokens.amber;
    final tone = NereusTokens.readable(context, color);
    final String title;
    final String hint;
    final Widget? action;
    if (!hasPo) {
      title = 'Falta la orden de compra';
      hint = 'Registra la OC del cliente para cerrar la venta.';
      action = canWrite
          ? FilledButton.icon(
              onPressed: onAttach,
              icon: const Icon(Icons.attach_file, size: 16),
              label: const Text('Adjuntar OC'),
            )
          : null;
    } else if (!hasFile) {
      title = 'OC ${quote.poNumber} registrada, sin archivo';
      hint = 'Sube el PDF o la imagen de la OC para dejarla completa.';
      action = canWrite
          ? FilledButton.icon(
              onPressed: onFile,
              icon: const Icon(Icons.upload_file, size: 16),
              label: const Text('Subir archivo de la OC'),
            )
          : null;
    } else {
      title = 'OC ${quote.poNumber} con archivo';
      hint = onTech != null
          ? 'Todo listo: sigue la reunión técnico-comercial.'
          : 'La orden de compra está completa.';
      action = null;
    }
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(
            done ? Icons.check_circle_outline : Icons.assignment_late_outlined,
            size: 20,
            color: tone,
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 180, maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(color: tone, fontWeight: FontWeight.w800),
                ),
                Text(
                  hint,
                  style: TextStyle(
                    color: NereusTokens.text(context).withValues(alpha: 0.75),
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          ?action,
          if (hasFile && onView != null)
            OutlinedButton.icon(
              onPressed: onView,
              icon: const Icon(Icons.visibility_outlined, size: 16),
              label: const Text('Ver archivo'),
            ),
          if (done && canWrite && onTech != null)
            FilledButton.icon(
              onPressed: onTech,
              icon: const Icon(Icons.groups_outlined, size: 16),
              label: const Text('Pasar a reunión técnico-comercial'),
            ),
        ],
      ),
    );
  }
}

Future<void> _uploadPoFile(
  BuildContext context,
  WidgetRef ref,
  KildeQuote quote,
) async {
  final ClientPoFile? file;
  try {
    file = await pickClientPoFile();
  } on Object {
    if (context.mounted) {
      showFriendlyError(
        context,
        const ApiError(message: 'El archivo tiene que ser pdf, jpg o png.'),
      );
    }
    return;
  }
  if (file == null || !context.mounted) return;
  try {
    await ref
        .read(crmRepositoryProvider)
        .uploadClientPoFile(
          quotationId: quote.id,
          bytes: file.bytes,
          filename: file.name,
        );
    ref.invalidate(kildeQuotesProvider);
    ref.invalidate(opportunityQuotesProvider);
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Archivo de la OC subido.')));
  } on Object catch (error) {
    if (context.mounted) showFriendlyError(context, error);
  }
}

Future<void> _viewPo(
  BuildContext context,
  WidgetRef ref,
  KildeQuote quote,
) async {
  try {
    final bytes = await ref.read(crmRepositoryProvider).clientPoFile(quote.id);
    final name = (quote.poFile ?? '').split('/').last.toLowerCase();
    final isImage = isImageName(name);
    saveQuoteBytes(
      filename: name.isEmpty ? 'oc_${quote.number}.pdf' : name,
      bytes: bytes,
      mime: isImage
          ? (name.endsWith('.png') ? 'image/png' : 'image/jpeg')
          : 'application/pdf',
    );
  } on Object catch (error) {
    if (context.mounted) showFriendlyError(context, error);
  }
}

Future<void> _toTechMeeting(
  BuildContext context,
  WidgetRef ref,
  OpportunityItem deal,
  OpportunityStageItem target,
) async {
  final moved = await showPassToTechMeeting(
    context,
    ref,
    deal: deal,
    target: target,
  );
  if (!moved) return;
  ref.invalidate(opportunityDetailProvider(deal.id));
  refreshCrm(ref);
}
