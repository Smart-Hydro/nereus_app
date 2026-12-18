import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/async_body.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/domain/quote_file.dart';
import 'package:nereus_app/features/crm/domain/quote_share.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:nereus_app/features/crm/presentation/kilde_flow.dart';
import 'package:nereus_app/features/crm/presentation/quote_status_chip.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/core/format/nereus_format.dart';

final publicQuoteProvider = FutureProvider.autoDispose
    .family<KildeQuote, String>((
      ref,
      id,
    ) {
      return ref.watch(crmRepositoryProvider).quotation(id);
    });

/// Vista pública de una cotización. En la demo no pide sesión.
class CotizacionPublicScreen extends ConsumerStatefulWidget {
  const CotizacionPublicScreen({
    required this.id,
    this.demo = false,
    super.key,
  });

  final String id;
  final bool demo;

  @override
  ConsumerState<CotizacionPublicScreen> createState() =>
      _CotizacionPublicScreenState();
}

class _CotizacionPublicScreenState
    extends ConsumerState<CotizacionPublicScreen> {
  var _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.demo) {
      // No se puede cambiar un provider mientras se arma el árbol.
      Future(() {
        if (mounted) ref.read(dataModeProvider.notifier).useFixture();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final quote = ref.watch(publicQuoteProvider(widget.id));
    final live =
        !widget.demo && ref.watch(dataModeProvider) != NereusDataMode.fixture;
    final value = quote.value;
    return Scaffold(
      // Fuera del cuerpo para que los avisos (SnackBar) no tapen los botones.
      bottomNavigationBar: value == null
          ? null
          : _ActionBar(
              quote: value,
              live: live,
              busy: _busy,
              expired: _expired(value),
              canAnswer: _canAnswer(value),
              onDownload: () => _download(value, live),
              onAccept: () => _act('accept'),
              onReject: _reject,
            ),
      body: AsyncBody(
        isLoading: quote.isLoading,
        hasError: quote.hasError,
        isEmpty: quote.value == null,
        onRetry: () => ref.invalidate(publicQuoteProvider(widget.id)),
        emptyMessage: 'No encontramos esta cotización.',
        errorMessage: _errorMessage(quote, live: live),
        child: quote.value == null
            ? const SizedBox.shrink()
            : _Page(
                quote: quote.value!,
                live: live,
                demo: widget.demo,
                expired: _expired(quote.value!),
              ),
      ),
    );
  }

  String _errorMessage(AsyncValue<KildeQuote> quote, {required bool live}) {
    if (!quote.hasError) return 'No encontramos esta cotización.';
    if (live) {
      return 'En vivo esta cotización se abre con tu sesión de Nereus. '
          'El enlace de la demostración no pide cuenta.';
    }
    return userFacingErrorMessage(quote.error ?? 'Error');
  }

  bool _expired(KildeQuote quote) => quoteShowsExpired(
    status: quote.status,
    validUntil: quote.validUntil,
  );

  bool _canAnswer(KildeQuote quote) {
    if (_expired(quote)) return false;
    if (quote.immutable) return false;
    if (quote.discountStatus == 'pending') return false;
    return quote.status != 'accepted' && quote.status != 'rejected';
  }

  Future<void> _download(KildeQuote quote, bool live) async {
    setState(() => _busy = true);
    try {
      final List<int> bytes;
      final String mime;
      final String filename;
      if (live) {
        bytes = await ref.read(crmRepositoryProvider).quotationPdf(quote.id);
        mime = 'application/pdf';
        filename = 'cotizacion_${quote.id}.pdf';
      } else {
        bytes = utf8.encode(quoteDocument(quote));
        mime = 'text/plain;charset=utf-8';
        filename = 'cotizacion_${quote.id}.txt';
      }
      saveQuoteBytes(filename: filename, bytes: bytes, mime: mime);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(live ? 'PDF descargado.' : 'Resumen descargado.'),
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(userFacingErrorMessage(error))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _act(String action, [Map<String, dynamic>? body]) async {
    setState(() => _busy = true);
    try {
      await ref
          .read(crmRepositoryProvider)
          .quoteAction(widget.id, action, body);
      ref.invalidate(publicQuoteProvider(widget.id));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            action == 'accept'
                ? 'Cotización aprobada.'
                : 'Cotización rechazada.',
          ),
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(userFacingErrorMessage(error))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject() async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Motivo de rechazo'),
        content: TextField(controller: controller, maxLines: 3),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Rechazar'),
          ),
        ],
      ),
    );
    final text = controller.text.trim();
    controller.dispose();
    if (ok != true || text.isEmpty || !mounted) return;
    await _act('reject', {'rejection_reason': text});
  }
}

/// Cotización lista para leer, descargar y responder: encabezado de marca,
/// datos clave, detalle de ítems, total y acciones siempre a la vista.
class _Page extends StatelessWidget {
  const _Page({
    required this.quote,
    required this.live,
    required this.demo,
    required this.expired,
  });

  final KildeQuote quote;
  final bool live;
  final bool demo;
  final bool expired;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      children: [
        _Brand(demo: demo),
        Expanded(
          child: Container(
            color: dark ? null : NereusTokens.navy.withValues(alpha: 0.03),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 880),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Banner(quote: quote, expired: expired),
                        _Document(quote: quote, expired: expired),
                        const SizedBox(height: 16),
                        _Footer(live: live),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.demo});

  final bool demo;

  @override
  Widget build(BuildContext context) {
    final ink = NereusTokens.text(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: NereusTokens.panel(context),
        border: Border(
          bottom: BorderSide(color: NereusTokens.hairline(context)),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Row(
            children: [
              Image.asset('assets/images/ikolu3-mark.png', height: 30),
              const SizedBox(width: 10),
              Text(
                'Smart Hydro',
                style: TextStyle(
                  color: ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.3,
                ),
              ),
              const Spacer(),
              if (demo)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: NereusTokens.amber.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'DEMOSTRACIÓN',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: NereusTokens.readable(context, NereusTokens.amber),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Notice {
  const _Notice(this.icon, this.color, this.text);

  final IconData icon;
  final Color color;
  final String text;
}

/// Aviso según el estado: aprobada, vencida, rechazada o descuento por aprobar.
class _Banner extends StatelessWidget {
  const _Banner({required this.quote, required this.expired});

  final KildeQuote quote;
  final bool expired;

  @override
  Widget build(BuildContext context) {
    final _Notice? info;
    if (quote.status == 'accepted') {
      info = const _Notice(
        LucideIcons.circleCheck,
        NereusTokens.emerald,
        'Esta cotización ya fue aprobada. ¡Gracias por tu confianza!',
      );
    } else if (quote.status == 'rejected') {
      final reason = quote.rejectionReason ?? '';
      info = _Notice(
        LucideIcons.circleX,
        NereusTokens.danger,
        'Esta cotización fue rechazada.'
        '${reason.isEmpty ? '' : ' Motivo: $reason'}',
      );
    } else if (expired) {
      info = const _Notice(
        LucideIcons.clockAlert,
        NereusTokens.danger,
        'Esta cotización venció. Pide una nueva vigencia a tu ejecutivo.',
      );
    } else if (quote.discountStatus == 'pending') {
      info = const _Notice(
        LucideIcons.hourglass,
        NereusTokens.amber,
        'El descuento de esta cotización está pendiente de aprobación.',
      );
    } else {
      info = null;
    }
    if (info == null) return const SizedBox.shrink();
    final tone = NereusTokens.readable(context, info.color);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: info.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: info.color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(info.icon, size: 20, color: tone),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              info.text,
              style: TextStyle(color: tone, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _Document extends StatelessWidget {
  const _Document({required this.quote, required this.expired});

  final KildeQuote quote;
  final bool expired;

  @override
  Widget build(BuildContext context) {
    final ink = NereusTokens.text(context);
    final muted = ink.withValues(alpha: 0.65);
    final tone = NereusTokens.readable(context, NereusTokens.hydroBlue);
    final until = quote.validUntil ?? '';
    final facts = <(IconData, String, String)>[
      (LucideIcons.building2, 'Cliente', quote.clientName ?? '—'),
      if (until.isNotEmpty)
        (
          LucideIcons.calendarClock,
          expired ? 'Venció el' : 'Vigente hasta',
          NereusFormat.date(until),
        ),
      (LucideIcons.layers, 'Versión', 'v${quote.version}'),
      if (quote.isNubox)
        (LucideIcons.fileText, 'N° Nubox', quote.externalNumber ?? '—'),
      if ((quote.poNumber ?? '').isNotEmpty)
        (LucideIcons.receipt, 'Orden de compra', quote.poNumber!),
    ];
    return Container(
      decoration: BoxDecoration(
        color: NereusTokens.panel(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: NereusTokens.hairline(context)),
        boxShadow: NereusTokens.elevation1,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  tone.withValues(alpha: 0.12),
                  NereusTokens.lagoon.withValues(alpha: 0.05),
                ],
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'COTIZACIÓN',
                        style: TextStyle(
                          color: muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        quote.number,
                        style: TextStyle(
                          color: ink,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                QuoteStatusChip(status: quote.status, expired: expired),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 32,
                  runSpacing: 16,
                  children: [
                    for (final (icon, label, value) in facts)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: tone.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(icon, size: 17, color: tone),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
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
                              Text(
                                value,
                                style: TextStyle(
                                  color: ink,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  'Detalle',
                  style: TextStyle(
                    color: ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                _Lines(quote: quote),
                if ((quote.observation ?? '').isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: ink.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'OBSERVACIONES',
                          style: TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 0.7,
                            fontWeight: FontWeight.w700,
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          quote.observation!,
                          style: TextStyle(color: ink, height: 1.45),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                _Total(quote: quote),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Ítems: tabla en pantallas anchas, tarjetas en celular.
class _Lines extends StatelessWidget {
  const _Lines({required this.quote});

  final KildeQuote quote;

  @override
  Widget build(BuildContext context) {
    final ink = NereusTokens.text(context);
    final muted = ink.withValues(alpha: 0.65);
    final line = NereusTokens.hairline(context);
    if (quote.lines.isEmpty) {
      return Text(
        'El detalle de ítems está en el PDF de la cotización.',
        style: TextStyle(color: muted),
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final narrow = box.maxWidth < 560;
        TextStyle head() => TextStyle(
          fontSize: 10.5,
          letterSpacing: 0.7,
          fontWeight: FontWeight.w700,
          color: muted,
        );
        return Column(
          children: [
            if (!narrow)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: line)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Text('DESCRIPCIÓN', style: head()),
                    ),
                    Expanded(
                      flex: 1,
                      child: Text(
                        'CANT.',
                        textAlign: TextAlign.right,
                        style: head(),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        'PRECIO',
                        textAlign: TextAlign.right,
                        style: head(),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        'TOTAL',
                        textAlign: TextAlign.right,
                        style: head(),
                      ),
                    ),
                  ],
                ),
              ),
            for (final l in quote.lines)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: line)),
                ),
                child: narrow
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.name,
                            style: TextStyle(
                              color: ink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Text(
                                '${_qty(l.quantity)} × ${clp(l.unitPrice)}'
                                '${l.discount > 0 ? ' · ${_qty(l.discount)}% dcto.' : ''}',
                                style: TextStyle(color: muted, fontSize: 13),
                              ),
                              const Spacer(),
                              Text(
                                clp(l.total),
                                style: TextStyle(
                                  color: ink,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 5,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l.name,
                                  style: TextStyle(
                                    color: ink,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (l.discount > 0)
                                  Text(
                                    '${_qty(l.discount)}% de descuento',
                                    style: TextStyle(
                                      color: NereusTokens.readable(
                                        context,
                                        NereusTokens.emerald,
                                      ),
                                      fontSize: 12,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Expanded(
                            flex: 1,
                            child: Text(
                              _qty(l.quantity),
                              textAlign: TextAlign.right,
                              style: TextStyle(color: ink),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              clp(l.unitPrice),
                              textAlign: TextAlign.right,
                              style: TextStyle(color: muted),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              clp(l.total),
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                color: ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
          ],
        );
      },
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.quote});

  final KildeQuote quote;

  @override
  Widget build(BuildContext context) {
    final tone = NereusTokens.readable(context, NereusTokens.hydroBlue);
    final subtotal = quote.lines.fold<double>(0, (a, l) => a + l.total);
    final discount = quote.lines.isEmpty ? 0.0 : subtotal - quote.total;
    final muted = NereusTokens.text(context).withValues(alpha: 0.65);
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        constraints: const BoxConstraints(minWidth: 280),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: tone.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: tone.withValues(alpha: 0.2)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (discount.abs() >= 1) ...[
              Text(
                'Subtotal ${clp(subtotal)}',
                style: TextStyle(color: muted, fontSize: 13),
              ),
              Text(
                'Descuento −${clp(discount)}',
                style: TextStyle(color: muted, fontSize: 13),
              ),
              const SizedBox(height: 6),
            ],
            Text(
              'TOTAL',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w700,
                color: muted,
              ),
            ),
            Text(
              clp(quote.total),
              style: TextStyle(
                color: tone,
                fontSize: 30,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.live});

  final bool live;

  @override
  Widget build(BuildContext context) {
    final muted = NereusTokens.text(context).withValues(alpha: 0.55);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        live
            ? 'Documento emitido con Nereus · Smart Hydro'
            : 'Vista pública de demostración · Nereus · Smart Hydro',
        textAlign: TextAlign.center,
        style: TextStyle(color: muted, fontSize: 12),
      ),
    );
  }
}

/// Acciones siempre a la vista, abajo.
class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.quote,
    required this.live,
    required this.busy,
    required this.expired,
    required this.canAnswer,
    required this.onDownload,
    required this.onAccept,
    required this.onReject,
  });

  final KildeQuote quote;
  final bool live;
  final bool busy;
  final bool expired;
  final bool canAnswer;
  final VoidCallback onDownload;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: BoxDecoration(
        color: NereusTokens.panel(context),
        border: Border(top: BorderSide(color: NereusTokens.hairline(context))),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: busy ? null : onDownload,
                  icon: const Icon(LucideIcons.download, size: 16),
                  label: Text(live ? 'Descargar PDF' : 'Descargar'),
                ),
                OutlinedButton.icon(
                  onPressed: busy || !canAnswer ? null : onReject,
                  icon: const Icon(LucideIcons.x, size: 16),
                  label: const Text('Rechazar'),
                ),
                FilledButton.icon(
                  onPressed: busy || !canAnswer ? null : onAccept,
                  icon: const Icon(LucideIcons.check, size: 16),
                  label: Text(expired ? expiredQuoteAcceptLabel : 'Aprobar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _qty(double quantity) {
  if (quantity == quantity.roundToDouble()) return quantity.round().toString();
  return quantity.toString();
}
