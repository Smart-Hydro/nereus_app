import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/kilde_icons.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/quote_actions.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/presentation/quote_status_chip.dart';
import 'package:nereus_app/features/crm/presentation/quote_action_bar.dart';
import 'package:nereus_app/core/format/nereus_format.dart';

class QuoteSellerCard extends StatelessWidget {
  const QuoteSellerCard({
    required this.quote,
    required this.demo,
    required this.roleCode,
    required this.blocking,
    required this.onAction,
    required this.onText,
    required this.onPo,
    required this.onDownload,
    required this.onVersions,
    this.onNewVersion,
    this.onRfi,
    this.onPoFile,
    this.onAttach,
    this.onNuboxPdf,
    super.key,
  });

  final KildeQuote quote;
  final bool demo;
  final String? roleCode;
  final bool blocking;
  final void Function(String action) onAction;
  final void Function(String action, String label, String field) onText;
  final VoidCallback onPo;
  final VoidCallback onDownload;
  final VoidCallback onVersions;
  final VoidCallback? onNewVersion;
  final VoidCallback? onRfi;
  final VoidCallback? onPoFile;
  final VoidCallback? onAttach;
  final VoidCallback? onNuboxPdf;

  @override
  Widget build(BuildContext context) {
    final row = quote;
    final pending = row.discountStatus == 'pending';
    final expired =
        row.status != 'accepted' &&
        row.status != 'rejected' &&
        quoteShowsExpired(status: row.status, validUntil: row.validUntil);
    final ink = NereusTokens.text(context);
    final muted = ink.withValues(alpha: 0.72);
    final danger = NereusTokens.readable(context, NereusTokens.danger);
    final amber = NereusTokens.readable(context, NereusTokens.amber);
    final facts = <(IconData, String, Color?)>[
      if (row.validUntil != null)
        (
          KildeIcons.expires,
          '${expired ? 'Venció' : 'Vigente hasta'} '
              '${NereusFormat.date(row.validUntil)}',
          expired ? danger : null,
        ),
      if (row.receptionConfirmed)
        (KildeIcons.received, 'Recepción confirmada', null),
      if (row.responseOn != null)
        (
          KildeIcons.answered,
          'Respuesta ${NereusFormat.date(row.responseOn)}',
          null,
        ),
      if (row.poNumber != null)
        (KildeIcons.purchaseOrder, 'OC ${row.poNumber}', null),
      if (pending) (KildeIcons.discount, pendingDiscountLabel, amber),
      if (row.discountStatus == 'approved')
        (KildeIcons.discount, 'Descuento aprobado', null),
      if (row.discountStatus == 'rejected')
        (KildeIcons.discount, 'Descuento rechazado', danger),
    ];
    return Card(
      color: NereusTokens.panel(context),
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: NereusTokens.hairline(context)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        row.number,
                        style: TextStyle(
                          color: ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      QuoteStatusChip(status: row.status, expired: expired),
                      _Tag('v${row.version}'),
                      if (row.isNubox)
                        _Tag('Nubox N° ${row.externalNumber ?? '—'}'),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  clp(row.total),
                  style: TextStyle(
                    color: ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            if ((row.clientName ?? '').isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(KildeIcons.company, size: 14, color: muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      row.clientName!,
                      style: TextStyle(
                        color: ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if ((row.observation ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2, left: 20),
                child: Text(
                  NereusFormat.embedded(row.observation!),
                  style: TextStyle(color: muted, fontSize: 13.5),
                ),
              ),
            if (facts.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  for (final fact in facts)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(fact.$1, size: 14, color: fact.$3 ?? muted),
                        const SizedBox(width: 6),
                        Text(
                          fact.$2,
                          style: TextStyle(
                            color: fact.$3 ?? muted,
                            fontSize: 13,
                            fontWeight: fact.$3 == null
                                ? FontWeight.w500
                                : FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
            if ((row.objection ?? '').isNotEmpty)
              _Callout(
                label: 'Objeción',
                text: NereusFormat.embedded(row.objection!),
                tone: amber,
              ),
            if ((row.rejectionReason ?? '').isNotEmpty)
              _Callout(
                label: 'Rechazo',
                text: NereusFormat.embedded(row.rejectionReason!),
                tone: danger,
              ),
            if (blocking)
              _Callout(
                label: 'Consulta bloqueante',
                text: 'Hay una consulta técnica abierta: no se puede enviar.',
                tone: danger,
              ),
            if ((row.poFile ?? '').isNotEmpty)
              _PoFileLink(file: row.poFile!, onDownload: onPoFile),
            const SizedBox(height: 12),
            QuoteActionBar(
              quote: row,
              plan: planQuoteActions(
                row,
                roleCode: roleCode,
                blockingRfiOpen: blocking,
                canEdit: onNewVersion != null,
              ),
              demo: demo,
              onAction: onAction,
              onText: onText,
              onPo: onPo,
              onDownload: onDownload,
              onVersions: onVersions,
              onEdit: onNewVersion,
              onRfi: onRfi,
              onAttach: onAttach,
              onNuboxPdf: onNuboxPdf,
            ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final ink = NereusTokens.text(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: NereusTokens.hairline(context)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: ink.withValues(alpha: 0.8),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _Callout extends StatelessWidget {
  const _Callout({required this.label, required this.text, required this.tone});

  final String label;
  final String text;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border(left: BorderSide(color: tone, width: 3)),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: TextStyle(color: tone, fontWeight: FontWeight.w800),
            ),
            TextSpan(
              text: text,
              style: TextStyle(color: NereusTokens.text(context)),
            ),
          ],
        ),
        style: const TextStyle(fontSize: 13.5, height: 1.4),
      ),
    );
  }
}

class _PoFileLink extends StatelessWidget {
  const _PoFileLink({required this.file, this.onDownload});

  final String file;
  final VoidCallback? onDownload;

  @override
  Widget build(BuildContext context) {
    final ink = NereusTokens.text(context);
    final http = file.startsWith('http://') || file.startsWith('https://');
    if (!http || onDownload == null) {
      return SelectableText(
        'Archivo de OC: $file',
        style: TextStyle(
          color: ink,
          fontSize: 13.5,
          decoration: TextDecoration.underline,
        ),
      );
    }
    return TextButton(
      onPressed: onDownload,
      child: const Text('Archivo de OC'),
    );
  }
}
