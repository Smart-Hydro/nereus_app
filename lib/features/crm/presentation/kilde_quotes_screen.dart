import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/kilde_icons.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/crm/domain/quote_summary.dart';
import 'package:nereus_app/core/widgets/async_body.dart';
import 'package:nereus_app/core/widgets/confirm_dialog.dart';
import 'package:nereus_app/core/widgets/page_header.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/domain/quote_file.dart';
import 'package:nereus_app/features/crm/domain/quote_share.dart';
import 'package:nereus_app/features/crm/presentation/client_po_dialog.dart';
import 'package:nereus_app/features/crm/presentation/nubox_import_dialog.dart';
import 'package:nereus_app/features/crm/presentation/quote_action_bar.dart';
import 'package:nereus_app/features/crm/presentation/quote_attach_dialog.dart';
import 'package:nereus_app/features/crm/presentation/quote_new_version_dialog.dart';
import 'package:nereus_app/features/crm/presentation/quote_seller_card.dart';
import 'package:nereus_app/features/crm/presentation/quote_versions_dialog.dart';
import 'package:nereus_app/features/crm/presentation/rfi_create_dialog.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/crm/providers/kilde_providers.dart';
import 'package:nereus_app/features/crm/providers/crm_refresh.dart';

class KildeQuotesScreen extends ConsumerWidget {
  const KildeQuotesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(kildeQuotesProvider);
    final rows = snap.value ?? const <KildeQuote>[];
    final rfis = ref.watch(kildeRfisProvider).value ?? const <KildeRfi>[];
    final role = ref.watch(sessionProvider).value?.currentBranch?.roleCode;
    final demo = ref.watch(dataModeProvider) == NereusDataMode.fixture;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          PageHeader(
            title: 'Cotizaciones',
            subtitle:
                'Cotizaciones del pipeline: estado, vigencia y siguiente paso.',
            actions: [
              OutlinedButton.icon(
                onPressed: () => startNuboxImport(context, ref),
                icon: const Icon(KildeIcons.pdf, size: 18),
                label: const Text('Subir cotización (PDF)'),
              ),
            ],
          ),
          Expanded(
            child: AsyncBody(
              isLoading: snap.isLoading,
              hasError: snap.hasError,
              isEmpty: rows.isEmpty,
              emptyMessage: 'No hay cotizaciones. Créalas desde una oportunidad del pipeline.',
              errorMessage: snap.hasError
                  ? userFacingErrorMessage(snap.error ?? 'Error')
                  : 'No pudimos cargar las cotizaciones.',
              isNetworkError: isNetworkFailure(snap.error ?? 'Error'),
              onRetry: () => ref.invalidate(kildeQuotesProvider),
              child: _QuotesBoard(
                rows: rows,
                cardOf: (row) {
                  final blocking = rfis.any(
                    (rfi) =>
                        rfi.isOpen &&
                        rfi.blocking &&
                        (rfi.quotationId == row.id ||
                            (row.opportunityId != null &&
                                rfi.opportunityId == row.opportunityId)),
                  );
                  return QuoteSellerCard(
                    key: ValueKey('quote-${row.id}'),
                    quote: row,
                    demo: demo,
                    roleCode: role,
                    blocking: blocking,
                    onAction: (action) => _run(context, ref, row.id, action),
                    onText: (action, label, field) => _textAction(
                      context,
                      ref,
                      row.id,
                      action,
                      label,
                      field,
                    ),
                    onPo: () => _po(context, ref, row),
                    onDownload: () => _download(context, ref, row, demo),
                    onVersions: () => _versions(context, ref, row.id),
                    onNewVersion: !row.immutable && row.status != 'rejected'
                        ? () => _newVersion(context, ref, row)
                        : null,
                    onRfi: () => _rfi(context, ref, row),
                    onAttach: () => _attach(context, ref, row),
                    onNuboxPdf: row.isNubox
                        ? () => _downloadNubox(context, ref, row)
                        : null,
                    onPoFile: (row.poFile ?? '').startsWith('http')
                        ? () => _downloadPo(context, ref, row)
                        : null,
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _download(
    BuildContext context,
    WidgetRef ref,
    KildeQuote quote,
    bool demo,
  ) async {
    try {
      final bytes = demo
          ? utf8.encode(quoteDocument(quote))
          : await ref.read(crmRepositoryProvider).quotationPdf(quote.id);
      saveQuoteBytes(
        filename: demo
            ? 'cotizacion_${quote.id}.txt'
            : 'cotizacion_${quote.id}.pdf',
        bytes: bytes,
        mime: demo ? 'text/plain;charset=utf-8' : 'application/pdf',
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(demo ? 'Resumen descargado.' : 'PDF descargado.'),
        ),
      );
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    String id,
    String action,
  ) async {
    try {
      await ref.read(crmRepositoryProvider).quoteAction(id, action);
      ref.invalidate(kildeQuotesProvider);
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _textAction(
    BuildContext context,
    WidgetRef ref,
    String id,
    String action,
    String label,
    String field,
  ) async {
    final controller = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(label),
        content: TextField(controller: controller, maxLines: 3),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    final text = controller.text.trim();
    controller.dispose();
    if (ok != true || text.isEmpty) return;
    try {
      await ref.read(crmRepositoryProvider).quoteAction(id, action, {
        field: text,
      });
      ref.invalidate(kildeQuotesProvider);
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _newVersion(
    BuildContext context,
    WidgetRef ref,
    KildeQuote quote,
  ) async {
    final draft = await askNewQuoteVersion(context, quote);
    if (draft == null || !context.mounted) return;
    try {
      await ref
          .read(crmRepositoryProvider)
          .saveQuotationVersion(
            id: quote.id,
            validUntil: draft.validUntil,
            total: draft.total,
            items: draft.items,
          );
      ref.invalidate(kildeQuotesProvider);
      refreshCrm(ref);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Versión nueva creada.')),
      );
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _rfi(
    BuildContext context,
    WidgetRef ref,
    KildeQuote quote,
  ) async {
    final draft = await askRfi(context);
    if (draft == null || !context.mounted) return;
    final live = ref.read(dataModeProvider) != NereusDataMode.fixture;
    if (live && (quote.clientId == null || quote.clientId!.isEmpty)) {
      showFriendlyError(
        context,
        const ApiError(message: 'La cotización no tiene cliente.'),
      );
      return;
    }
    try {
      await ref
          .read(crmRepositoryProvider)
          .createRfi(
            question: draft.question,
            blocking: draft.blocking,
            clientId: quote.clientId,
            opportunityId: quote.opportunityId,
            quotationId: quote.id,
          );
      ref.invalidate(kildeRfisProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Consulta creada.')),
      );
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _attach(
    BuildContext context,
    WidgetRef ref,
    KildeQuote quote,
  ) async {
    final input = await askQuoteAttach(context);
    if (input == null || !context.mounted) return;
    try {
      await ref
          .read(crmRepositoryProvider)
          .uploadQuotationResource(
            quotationId: quote.id,
            name: input.name,
            bytes: input.file.bytes,
            filename: input.file.name,
            description: input.description,
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Archivo adjuntado.')),
      );
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PDF de Nubox descargado.')),
      );
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _downloadPo(
    BuildContext context,
    WidgetRef ref,
    KildeQuote quote,
  ) async {
    try {
      final bytes = await ref
          .read(crmRepositoryProvider)
          .clientPoFile(quote.id);
      saveQuoteBytes(
        filename: 'oc_${quote.id}.pdf',
        bytes: bytes,
        mime: 'application/pdf',
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('OC descargada.')),
      );
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _versions(BuildContext context, WidgetRef ref, String id) async {
    try {
      final versions = await ref
          .read(crmRepositoryProvider)
          .quotationVersions(id);
      if (!context.mounted) return;
      await showQuoteVersionsDialog(context, versions);
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }

  Future<void> _po(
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
      refreshCrm(ref);
      final opportunityId = quote.opportunityId;
      if (opportunityId != null && opportunityId.isNotEmpty) {
        ref.invalidate(opportunityDetailProvider(opportunityId));
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('OC registrada. La oportunidad quedó ganada.'),
        ),
      );
    } on Object catch (error) {
      if (context.mounted) showFriendlyError(context, error);
    }
  }
}

/// Resumen, búsqueda y filtros arriba; tarjetas abajo (dos columnas en ancho).
class _QuotesBoard extends StatefulWidget {
  const _QuotesBoard({required this.rows, required this.cardOf});

  final List<KildeQuote> rows;
  final Widget Function(KildeQuote quote) cardOf;

  @override
  State<_QuotesBoard> createState() => _QuotesBoardState();
}

class _QuotesBoardState extends State<_QuotesBoard> {
  QuoteFilter _filter = QuoteFilter.all;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final totals = quoteTotals(widget.rows);
    final shown = [
      for (final row in widget.rows)
        if (quoteMatches(row, _filter, _query)) row,
    ];
    final wide = MediaQuery.sizeOf(context).width >= 1100;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        _Summary(totals: totals),
        const SizedBox(height: 14),
        TextField(
          onChanged: (value) => setState(() => _query = value),
          decoration: const InputDecoration(
            prefixIcon: Icon(KildeIcons.search, size: 18),
            hintText: 'Buscar por número, cliente u OC…',
            isDense: true,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final filter in QuoteFilter.values)
              ChoiceChip(
                label: Text('${filter.label} (${totals.counts[filter]})'),
                selected: _filter == filter,
                onSelected: (_) => setState(() => _filter = filter),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                'Ninguna cotización coincide con el filtro.',
                style: TextStyle(
                  color: NereusTokens.text(context).withValues(alpha: 0.7),
                ),
              ),
            ),
          )
        else if (wide)
          LayoutBuilder(
            builder: (context, box) {
              final width = (box.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final row in shown)
                    SizedBox(width: width, child: widget.cardOf(row)),
                ],
              );
            },
          )
        else
          for (final row in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: widget.cardOf(row),
            ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.totals});

  final QuoteTotals totals;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      (
        'EN CURSO',
        clp(totals.openAmount),
        '${totals.counts[QuoteFilter.open]} cotizaciones',
        NereusTokens.hydroBlue,
      ),
      (
        'ACEPTADO',
        clp(totals.acceptedAmount),
        '${totals.counts[QuoteFilter.accepted]} cotizaciones',
        NereusTokens.emerald,
      ),
      (
        'VENCIDAS',
        '${totals.counts[QuoteFilter.expired]}',
        'crea una versión nueva',
        NereusTokens.danger,
      ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        // En celular van los tres en una fila, compactos: la lista es lo importante.
        final compact = box.maxWidth < 640;
        const columns = 3;
        final gap = compact ? 8.0 : 12.0;
        final width = (box.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final tile in tiles)
              SizedBox(
                width: width,
                child: Container(
                  padding: EdgeInsets.all(compact ? 10 : 14),
                  decoration: BoxDecoration(
                    color: NereusTokens.panel(context),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: NereusTokens.hairline(context)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tile.$1,
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 0.8,
                          fontWeight: FontWeight.w700,
                          color: NereusTokens.text(
                            context,
                          ).withValues(alpha: 0.65),
                        ),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          tile.$2,
                          style: TextStyle(
                            fontSize: compact ? 15 : 22,
                            fontWeight: FontWeight.w800,
                            color: NereusTokens.readable(context, tile.$4),
                          ),
                        ),
                      ),
                      if (!compact)
                        Text(
                          tile.$3,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: NereusTokens.text(
                              context,
                            ).withValues(alpha: 0.65),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
