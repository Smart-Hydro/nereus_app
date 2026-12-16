import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/quote_actions.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/domain/quote_share.dart';
import 'package:nereus_app/features/crm/presentation/kilde_flow.dart';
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
    final expired = quoteShowsExpired(
      status: row.status,
      validUntil: row.validUntil,
    );
    final ink = NereusTokens.text(context);
    return Card(
      color: NereusTokens.panel(context),
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: NereusTokens.hairline(context)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              row.number,
              style: TextStyle(
                color: ink,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            if ((row.clientName ?? '').isNotEmpty)
              Text(
                row.clientName!,
                style: TextStyle(color: ink, fontSize: 13.5),
              ),
            if ((row.observation ?? '').isNotEmpty)
              Text(
                NereusFormat.embedded(row.observation!),
                style: TextStyle(color: ink, fontSize: 13.5),
              ),
            const SizedBox(height: 4),
            Text(
              [
                'v${row.version}',
                if (row.isNubox) 'Nubox N° ${row.externalNumber ?? '—'}',
                if (row.status.isNotEmpty) quoteStatusLabel(row.status),
                if (expired) 'Vencida',
                clp(row.total),
                if (row.validUntil != null)
                  'vigente hasta ${NereusFormat.date(row.validUntil)}',
                if (pending) pendingDiscountLabel,
                if (row.discountStatus == 'approved') 'descuento aprobado',
                if (row.discountStatus == 'rejected') 'descuento rechazado',
                if (row.receptionConfirmed) 'recepción confirmada',
                if (row.responseOn != null)
                  'respuesta ${NereusFormat.date(row.responseOn)}',
                if (row.poNumber != null) 'OC ${row.poNumber}',
              ].join(' · '),
              style: TextStyle(color: ink, fontSize: 13.5, height: 1.4),
            ),
            if ((row.objection ?? '').isNotEmpty)
              Text(
                'Objeción: ${NereusFormat.embedded(row.objection!)}',
                style: TextStyle(color: ink, fontSize: 13.5),
              ),
            if ((row.rejectionReason ?? '').isNotEmpty)
              Text(
                'Rechazo: ${NereusFormat.embedded(row.rejectionReason!)}',
                style: TextStyle(color: ink, fontSize: 13.5),
              ),
            if (row.parentId != null)
              Text(
                'Versión anterior: ${row.parentId}',
                style: TextStyle(color: ink, fontSize: 13.5),
              ),
            if ((row.poFile ?? '').isNotEmpty)
              _PoFileLink(file: row.poFile!, onDownload: onPoFile),
            if (blocking)
              Text(
                'RFI bloqueante abierta: no se puede enviar.',
                style: TextStyle(
                  color: ink,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            const SizedBox(height: 8),
            SelectableText(
              quoteShareUrl(row.id, demo: demo),
              style: TextStyle(color: ink, fontSize: 12.5),
            ),
            const SizedBox(height: 8),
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
