import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/quote_actions.dart';
import 'package:nereus_app/features/crm/domain/quote_share.dart';

/// Una acción principal según el estado y el resto en el menú «Más».
class QuoteActionBar extends StatelessWidget {
  const QuoteActionBar({
    required this.quote,
    required this.plan,
    required this.demo,
    required this.onAction,
    required this.onText,
    required this.onPo,
    required this.onDownload,
    required this.onVersions,
    this.onEdit,
    this.onRfi,
    this.onAttach,
    this.onNuboxPdf,
    super.key,
  });

  final KildeQuote quote;
  final QuoteActionPlan plan;
  final bool demo;
  final void Function(String action) onAction;
  final void Function(String action, String label, String field) onText;
  final VoidCallback onPo;
  final VoidCallback onDownload;
  final VoidCallback onVersions;
  final VoidCallback? onEdit;
  final VoidCallback? onRfi;
  final VoidCallback? onAttach;
  final VoidCallback? onNuboxPdf;

  void _run(QuoteAction action) {
    switch (action) {
      case QuoteAction.send:
        onAction('send');
      case QuoteAction.confirmReception:
        onAction('confirm_reception');
      case QuoteAction.accept:
        onAction('accept');
      case QuoteAction.object:
        onText('object', 'Objeción', 'objection');
      case QuoteAction.reject:
        onText('reject', 'Motivo de rechazo', 'rejection_reason');
      case QuoteAction.approveDiscount:
        onAction('approve_discount');
      case QuoteAction.rejectDiscount:
        onAction('reject_discount');
      case QuoteAction.registerPo:
        onPo();
      case QuoteAction.edit || QuoteAction.newVersion:
        onEdit?.call();
    }
  }

  Future<void> _copyLink(BuildContext context) async {
    final url = quoteShareUrl(quote.id, demo: demo);
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Enlace copiado')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = plan.primary;
    return Row(
      children: [
        if (primary != null)
          Tooltip(
            message: primary.reason ?? '',
            child: FilledButton(
              onPressed: primary.enabled ? () => _run(primary.action) : null,
              child: Text(primary.action.label),
            ),
          ),
        const Spacer(),
        PopupMenuButton<String>(
          tooltip: 'Más acciones',
          icon: const Icon(Icons.more_horiz),
          onSelected: (value) => _onMenu(context, value),
          itemBuilder: (_) => [
            for (final item in plan.more)
              PopupMenuItem(
                value: 'plan:${item.action.name}',
                enabled: item.enabled,
                child: Text(item.action.label),
              ),
            if (plan.more.isNotEmpty) const PopupMenuDivider(),
            const PopupMenuItem(value: 'share', child: Text('Copiar enlace')),
            const PopupMenuItem(
              value: 'public',
              child: Text('Vista pública'),
            ),
            PopupMenuItem(
              value: 'download',
              child: Text(demo ? 'Descargar resumen' : 'Descargar PDF'),
            ),
            const PopupMenuItem(value: 'versions', child: Text('Versiones')),
            if (onNuboxPdf != null)
              const PopupMenuItem(
                value: 'nubox',
                child: Text('PDF de Nubox'),
              ),
            if (onAttach != null)
              const PopupMenuItem(
                value: 'attach',
                child: Text('Adjuntar archivo'),
              ),
            if (onRfi != null)
              const PopupMenuItem(
                value: 'rfi',
                child: Text('Consulta técnica'),
              ),
          ],
        ),
      ],
    );
  }

  void _onMenu(BuildContext context, String value) {
    if (value.startsWith('plan:')) {
      _run(QuoteAction.values.byName(value.substring(5)));
      return;
    }
    switch (value) {
      case 'share':
        _copyLink(context);
      case 'public':
        context.go(quoteSharePath(quote.id, demo: demo));
      case 'download':
        onDownload();
      case 'versions':
        onVersions();
      case 'nubox':
        onNuboxPdf?.call();
      case 'attach':
        onAttach?.call();
      case 'rfi':
        onRfi?.call();
    }
  }
}
