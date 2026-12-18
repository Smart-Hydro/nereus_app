import 'package:flutter/material.dart';
import 'package:nereus_app/core/format/nereus_format.dart';
import 'package:nereus_app/core/theme/kilde_icons.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/domain/levantamiento_filters.dart';

/// Color de cada etapa; el mismo en el chip, el ícono y el borde.
Color levantamientoStageColor(LevantamientoStage stage) => switch (stage) {
  LevantamientoStage.toFill => NereusTokens.amber,
  LevantamientoStage.ready => NereusTokens.emerald,
  LevantamientoStage.quoted => NereusTokens.hydroBlue,
  LevantamientoStage.unassigned => NereusTokens.slateMuted,
};

IconData levantamientoStageIcon(LevantamientoStage stage) => switch (stage) {
  LevantamientoStage.toFill => Icons.edit_note_rounded,
  LevantamientoStage.ready => Icons.task_alt_rounded,
  LevantamientoStage.quoted => KildeIcons.quote,
  LevantamientoStage.unassigned => Icons.help_outline_rounded,
};

enum LevantamientoMenu {
  open('Abrir formulario'),
  answers('Ver respuestas'),
  opportunity('Ver oportunidad'),
  copyLink('Copiar enlace'),
  preview('Vista previa'),
  edit('Editar formulario'),
  delete('Borrar');

  const LevantamientoMenu(this.label);

  final String label;
}

/// Un levantamiento: quién es, en qué va y el siguiente paso.
class LevantamientoCard extends StatelessWidget {
  const LevantamientoCard({
    required this.row,
    required this.contact,
    required this.onPrimary,
    required this.onMenu,
    super.key,
  });

  final Levantamiento row;
  final String? contact;

  /// Acción principal según la etapa (llenar, cotizar o ver la cotización).
  final VoidCallback? onPrimary;
  final ValueChanged<LevantamientoMenu> onMenu;

  @override
  Widget build(BuildContext context) {
    final stage = levantamientoStageOf(row);
    final tone = NereusTokens.readable(context, levantamientoStageColor(stage));
    final ink = NereusTokens.text(context);
    final muted = ink.withValues(alpha: 0.72);
    final place = [
      if ((row.clientName ?? '').isNotEmpty) row.clientName!,
      if ((row.plantName ?? '').isNotEmpty) row.plantName!,
    ].join(' · ');
    final when = row.isCompleted
        ? 'Completado ${NereusFormat.date(row.completedAt ?? row.createdAt)}'
        : 'Creado ${NereusFormat.date(row.createdAt)}';
    final facts = <(IconData, String)>[
      if (place.isNotEmpty) (KildeIcons.company, place),
      if ((row.businessLineName ?? '').isNotEmpty)
        (Icons.layers_outlined, row.businessLineName!),
      if ((contact ?? '').isNotEmpty) (KildeIcons.owner, contact!),
      (KildeIcons.due, when),
    ];
    final (label, enabled, icon) = switch (stage) {
      LevantamientoStage.toFill => ('Llenar', true, Icons.edit_outlined),
      LevantamientoStage.ready => (
        'Crear cotización',
        row.canCreateQuotation,
        KildeIcons.newQuote,
      ),
      LevantamientoStage.quoted => (
        'Ver cotización',
        true,
        KildeIcons.quote,
      ),
      LevantamientoStage.unassigned => (
        'Abrir formulario',
        true,
        Icons.open_in_new,
      ),
    };
    return Container(
      decoration: BoxDecoration(
        color: NereusTokens.panel(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: NereusTokens.hairline(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: tone),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            row.title,
                            style: TextStyle(
                              color: ink,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        _StageChip(stage: stage, tone: tone),
                        _Menu(row: row, onSelected: onMenu),
                      ],
                    ),
                    const SizedBox(height: 4),
                    for (final fact in facts)
                      Padding(
                        padding: const EdgeInsets.only(top: 3, right: 8),
                        child: Row(
                          children: [
                            Icon(fact.$1, size: 14, color: muted),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                fact.$2,
                                style: TextStyle(color: muted, fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Tooltip(
                        message: !enabled && stage == LevantamientoStage.ready
                            ? 'Aún no se puede cotizar este levantamiento.'
                            : '',
                        child:
                            stage == LevantamientoStage.toFill ||
                                stage == LevantamientoStage.ready
                            ? FilledButton.icon(
                                onPressed: enabled ? onPrimary : null,
                                icon: Icon(icon, size: 16),
                                label: Text(label),
                              )
                            : OutlinedButton.icon(
                                onPressed: onPrimary,
                                icon: Icon(icon, size: 16),
                                label: Text(label),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StageChip extends StatelessWidget {
  const _StageChip({required this.stage, required this.tone});

  final LevantamientoStage stage;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 8, top: 2),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(levantamientoStageIcon(stage), size: 13, color: tone),
          const SizedBox(width: 5),
          Text(
            switch (stage) {
              LevantamientoStage.toFill => 'Por llenar',
              LevantamientoStage.ready => 'Listo',
              LevantamientoStage.quoted => 'Cotizado',
              LevantamientoStage.unassigned => 'Sin empresa',
            },
            style: TextStyle(
              color: tone,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _Menu extends StatelessWidget {
  const _Menu({required this.row, required this.onSelected});

  final Levantamiento row;
  final ValueChanged<LevantamientoMenu> onSelected;

  @override
  Widget build(BuildContext context) {
    final hasSlug = (row.slug ?? '').isNotEmpty;
    return PopupMenuButton<LevantamientoMenu>(
      tooltip: 'Más acciones',
      icon: const Icon(Icons.more_horiz, size: 20),
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final item in LevantamientoMenu.values)
          if ((item != LevantamientoMenu.opportunity ||
                  row.opportunityId != null) &&
              (hasSlug ||
                  (item != LevantamientoMenu.copyLink &&
                      item != LevantamientoMenu.preview)))
            PopupMenuItem(
              value: item,
              child: Text(
                item.label,
                style: item == LevantamientoMenu.delete
                    ? TextStyle(color: Theme.of(context).colorScheme.error)
                    : null,
              ),
            ),
      ],
    );
  }
}
