import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/feedback/data/feedback_repository.dart';
import 'package:nereus_app/features/feedback/presentation/capture_editor.dart';

part 'feedback_form.dart';
part 'feedback_detail.dart';

/// Captura un [RepaintBoundary] como PNG, o null si no se puede.
Future<Uint8List?> captureBoundary(GlobalKey key) async {
  await WidgetsBinding.instance.endOfFrame;
  final boundary = key.currentContext?.findRenderObject();
  if (boundary is! RenderRepaintBoundary || !boundary.hasSize) return null;
  final image = await boundary.toImage(
    pixelRatio: (2048 / boundary.size.longestSide).clamp(0.1, 2.0),
  );
  try {
    return (await image.toByteData(format: ui.ImageByteFormat.png))?.buffer
        .asUint8List();
  } finally {
    image.dispose();
  }
}

Future<void> openFeedback(
  BuildContext context,
  WidgetRef ref, {
  required GlobalKey page,
  required String screen,
}) async {
  if (ref.read(dataModeProvider) == NereusDataMode.fixture) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Inicia sesión con tu cuenta para enviar reportes.'),
      ),
    );
    return;
  }
  // La captura se toma antes de abrir el panel para que muestre la pantalla
  // tal como estaba, incluido el modal que la persona tenía abierto.
  Uint8List? snapshot;
  try {
    snapshot = await captureBoundary(page);
  } on Object {
    snapshot = null;
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) =>
        FeedbackCenter(page: page, screen: screen, snapshot: snapshot),
  );
}

/// Clave del límite que envuelve toda la app (incluye modales).
final appCaptureKey = GlobalKey(debugLabel: 'app-capture');

/// Envuelve la app: botón de soporte siempre visible y clicable, incluso
/// con un modal abierto, y captura de pantalla completa.
class FeedbackLauncher extends ConsumerWidget {
  const FeedbackLauncher({
    required this.child,
    required this.navigatorKey,
    required this.screen,
    required this.visible,
    required this.bottomInset,
    super.key,
  });
  final Widget child;
  final GlobalKey<NavigatorState> navigatorKey;
  final String Function() screen;
  final bool visible;
  final double bottomInset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(key: appCaptureKey, child: child),
        ),
        if (visible)
          Positioned(
            right: 16,
            bottom: 16 + bottomInset,
            child: Material(
              color: Theme.of(context).colorScheme.primary,
              shape: const CircleBorder(),
              elevation: 6,
              child: Semantics(
                button: true,
                label: 'Soporte y feedback',
                child: InkWell(
                  key: const ValueKey('feedback-launcher'),
                  customBorder: const CircleBorder(),
                  onTap: () {
                    final target = navigatorKey.currentContext;
                    if (target == null) return;
                    openFeedback(
                      target,
                      ref,
                      page: appCaptureKey,
                      screen: screen(),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Icon(
                      Icons.support_agent,
                      color: Theme.of(context).colorScheme.onPrimary,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class FeedbackButton extends ConsumerWidget {
  const FeedbackButton({required this.page, required this.screen, super.key});
  final GlobalKey page;
  final String screen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void open() => openFeedback(context, ref, page: page, screen: screen);

    if (MediaQuery.sizeOf(context).width >= 1250) {
      return TextButton.icon(
        onPressed: open,
        icon: const Icon(Icons.feedback_outlined, size: 18),
        label: const Text('Feedback'),
      );
    }
    return IconButton(
      onPressed: open,
      visualDensity: VisualDensity.compact,
      tooltip: 'Feedback y soporte',
      icon: const Icon(Icons.feedback_outlined, size: 20),
    );
  }
}

class FeedbackCenter extends ConsumerStatefulWidget {
  const FeedbackCenter({
    required this.page,
    required this.screen,
    this.snapshot,
    super.key,
  });
  final GlobalKey page;
  final String screen;

  /// Captura de pantalla tomada justo antes de abrir el panel.
  final Uint8List? snapshot;
  @override
  ConsumerState<FeedbackCenter> createState() => _FeedbackCenterState();
}

class _FeedbackCenterState extends ConsumerState<FeedbackCenter> {
  late final repo = ref.read(productFeedbackProvider);
  late Future<FeedbackInbox> inbox = repo.list();
  String filter = '';
  bool sent = false;

  void reload() => setState(() {
    inbox = repo.list();
  });

  Future<void> create({String kind = 'BUG'}) async {
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ReportForm(
        initialKind: kind,
        page: widget.page,
        screen: widget.screen,
        snapshot: widget.snapshot,
        repo: repo,
      ),
    );
    if (!mounted || ok != true) return;
    sent = true;
    filter = '';
    reload();
  }

  Future<void> open(FeedbackTicket ticket, bool manage) async {
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ReportDetail(ticket: ticket, repo: repo, manage: manage),
    );
    if (mounted && (ok ?? false)) {
      sent = false;
      reload();
    }
  }

  Future<void> createOfKind(String kind) => create(kind: kind);

  Widget _quickStart(BuildContext context) {
    final cards = [
      for (final k in const ['BUG', 'IDEA', 'QUESTION'])
        _QuickStart(kind: k, onTap: () => createOfKind(k)),
    ];
    final narrow = MediaQuery.sizeOf(context).width < 620;
    if (narrow) {
      return Column(
        children: [
          for (final c in cards) ...[c, const SizedBox(height: 8)],
        ],
      );
    }
    return Row(
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          Expanded(child: cards[i]),
          if (i < cards.length - 1) const SizedBox(width: 10),
        ],
      ],
    );
  }

  Widget _filters(FeedbackInbox data) {
    int count(String status) =>
        data.items.where((t) => status.isEmpty || t.status == status).length;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final entry in {'': 'Todos', ...feedbackStates}.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                showCheckmark: false,
                label: Text('${entry.value} · ${count(entry.key)}'),
                selected: filter == entry.key,
                onSelected: (_) => setState(() => filter = entry.key),
              ),
            ),
        ],
      ),
    );
  }

  Widget _empty(BuildContext context) {
    final theme = Theme.of(context);
    final filtered = filter.isNotEmpty;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              filtered ? Icons.filter_list_off : Icons.forum_outlined,
              size: 44,
              color: theme.colorScheme.primary.withValues(alpha: 0.55),
            ),
            const SizedBox(height: 12),
            Text(
              filtered ? 'Sin reportes en este estado' : 'Aún no hay reportes',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              filtered
                  ? 'Prueba con otro estado o vuelve a «Todos».'
                  : 'Cuéntanos qué te gustaría mejorar. Lo leemos y te '
                        'respondemos aquí mismo.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 740, maxHeight: 760),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.support_agent, color: primary),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Feedback y soporte',
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Cuéntanos qué pasa o qué te gustaría mejorar en '
                          'Nereus.',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Actualizar reportes',
                    onPressed: reload,
                    icon: const Icon(Icons.refresh),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (sent) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: NereusTokens.emerald.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        color: NereusTokens.badgeInk(
                          context,
                          NereusTokens.emerald,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Reporte recibido. Aquí puedes consultar la '
                          'respuesta y la fecha estimada.',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
              _quickStart(context),
              const SizedBox(height: 22),
              Expanded(
                child: FutureBuilder<FeedbackInbox>(
                  future: inbox,
                  builder: (context, snap) {
                    if (snap.hasError) {
                      return Center(
                        child: TextButton.icon(
                          onPressed: reload,
                          icon: const Icon(Icons.refresh),
                          label: const Text(
                            'No pudimos cargar los reportes. Reintentar',
                          ),
                        ),
                      );
                    }
                    if (!snap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final data = snap.requireData;
                    final rows = data.items
                        .where((t) => filter.isEmpty || t.status == filter)
                        .toList();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                data.canManage
                                    ? 'Bandeja de la sucursal'
                                    : 'Mis reportes',
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                            FilledButton.icon(
                              onPressed: create,
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('Nuevo reporte'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _filters(data),
                        const SizedBox(height: 12),
                        Expanded(
                          child: rows.isEmpty
                              ? _empty(context)
                              : ListView.separated(
                                  itemCount: rows.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 10),
                                  itemBuilder: (context, i) => _ReportCard(
                                    ticket: rows[i],
                                    showAuthor: data.canManage,
                                    onTap: () => open(rows[i], data.canManage),
                                  ),
                                ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Icono y color de cada tipo de reporte.
IconData feedbackKindIcon(String kind) => switch (kind) {
  'BUG' => Icons.bug_report_outlined,
  'IDEA' => Icons.lightbulb_outline,
  _ => Icons.help_outline,
};

Color feedbackKindColor(String kind) => switch (kind) {
  'BUG' => NereusTokens.danger,
  'IDEA' => NereusTokens.amber,
  _ => NereusTokens.hydroBlue,
};

Color feedbackStateColor(String status) => switch (status) {
  'REVIEW' => NereusTokens.amber,
  'PLANNED' => const Color(0xFF6B4FBB),
  'DONE' => NereusTokens.emerald,
  _ => NereusTokens.hydroBlue,
};

/// Acceso rápido: abre el formulario con el tipo ya elegido.
class _QuickStart extends StatelessWidget {
  const _QuickStart({required this.kind, required this.onTap});
  final String kind;
  final VoidCallback onTap;

  static const _titles = {
    'BUG': 'Reportar un problema',
    'IDEA': 'Proponer una mejora',
    'QUESTION': 'Hacer una consulta',
  };
  static const _hints = {
    'BUG': 'Algo no funciona como esperabas',
    'IDEA': 'Una idea para mejorar Nereus',
    'QUESTION': '¿Cómo se hace algo?',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = feedbackKindColor(kind);
    final ink = NereusTokens.badgeInk(context, base);
    return Material(
      color: base.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(feedbackKindIcon(kind), color: ink),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _titles[kind]!,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(_hints[kind]!, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Un reporte en la lista: tipo, título, dónde y cuándo, y cómo va.
class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.ticket,
    required this.showAuthor,
    required this.onTap,
  });
  final FeedbackTicket ticket;
  final bool showAuthor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = ticket;
    final base = feedbackKindColor(t.kind);
    final meta = [
      if (t.screen.isNotEmpty) t.screen,
      if (showAuthor && t.author.isNotEmpty) t.author,
      if (t.created != null) NereusFormat.dateOf(t.created!),
    ].join(' · ');
    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: theme.dividerColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Tooltip(
                message: feedbackKinds[t.kind] ?? t.kind,
                child: Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: base.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    feedbackKindIcon(t.kind),
                    size: 20,
                    color: NereusTokens.badgeInk(context, base),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(meta, style: theme.textTheme.bodySmall),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _StateTag(t.status),
                        if (t.hasScreenshot)
                          Tooltip(
                            message: 'Incluye captura',
                            child: Icon(
                              Icons.image_outlined,
                              size: 17,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        if (t.response.isNotEmpty)
                          Tooltip(
                            message: 'Ya tiene respuesta',
                            child: Icon(
                              Icons.mark_chat_read_outlined,
                              size: 17,
                              color: NereusTokens.badgeInk(
                                context,
                                NereusTokens.emerald,
                              ),
                            ),
                          ),
                        if (t.eta != null && t.status != 'DONE')
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.event_outlined,
                                size: 15,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Estimado para el ${NereusFormat.dateOf(t.eta!)}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StateTag extends StatelessWidget {
  const _StateTag(this.status);
  final String status;
  @override
  Widget build(BuildContext context) {
    final base = feedbackStateColor(status);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: base.withValues(alpha: 0.14),
      ),
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 10),
      child: Text(
        feedbackStates[status] ?? status,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: NereusTokens.badgeInk(context, base),
        ),
      ),
    );
  }
}
