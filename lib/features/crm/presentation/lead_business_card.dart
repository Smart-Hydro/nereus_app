import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nereus_app/core/theme/kilde_icons.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/core/widgets/async_body.dart';
import 'package:nereus_app/features/crm/domain/chile_regions.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_board.dart';
import 'package:url_launcher/url_launcher.dart';

/// Tarjeta de presentación del prospecto: quién es, dónde está y cómo
/// contactarlo, con los botones de llamar, escribir y copiar a mano.
class LeadBusinessCard extends StatelessWidget {
  const LeadBusinessCard({
    required this.lead,
    required this.columnTone,
    this.planta,
    super.key,
  });

  final LeadItem lead;

  /// Color de la columna del tablero en que está el prospecto.
  final Color columnTone;

  /// Planta vinculada, si la hay.
  final String? planta;

  String get _where {
    final region = chileRegion(
      lead.region.isNotEmpty ? lead.region : lead.regionEffective,
    )?.short;
    return [
      if (lead.commune.trim().isNotEmpty) lead.commune.trim(),
      ?region,
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final column = leadColumnOf(lead);
    final overdue = leadRequirementOverdue(lead);
    final jobAndCompany = [
      if ((lead.jobTitleName ?? '').isNotEmpty) lead.jobTitleName!,
      if ((lead.company ?? '').isNotEmpty) lead.company!,
    ].join(' · ');
    final where = _where;
    final place = [
      if ((planta ?? '').isNotEmpty) 'Planta $planta',
      if (where.isNotEmpty) where,
    ].join(' · ');

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            columnTone.withValues(alpha: 0.10),
            theme.colorScheme.surface,
          ],
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ColoredBox(color: columnTone, child: const SizedBox(width: 5)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Initials(name: lead.name, tone: columnTone),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  lead.name,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (jobAndCompany.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      jobAndCompany,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(color: muted),
                                    ),
                                  ),
                                if (place.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Row(
                                      children: [
                                        Icon(
                                          KildeIcons.origin,
                                          size: 14,
                                          color: muted,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            place,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(color: muted),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          StatusChip(
                            label: leadStatusLabel(lead.status),
                            tone: switch (lead.status) {
                              'CONVERTED' => NereusTokens.emerald,
                              'LOST' || 'ARCHIVED' => NereusTokens.danger,
                              _ => NereusTokens.hydroBlue,
                            },
                            dot: true,
                          ),
                          StatusChip(label: column.label, tone: columnTone),
                          if (overdue)
                            const StatusChip(
                              label: 'Acción vencida',
                              tone: NereusTokens.danger,
                              icon: KildeIcons.overdue,
                            ),
                        ],
                      ),
                      if ((lead.phone ?? '').isNotEmpty ||
                          (lead.email ?? '').isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Divider(height: 1, color: theme.dividerColor),
                        const SizedBox(height: 6),
                        if ((lead.phone ?? '').isNotEmpty)
                          _ContactRow(
                            icon: KildeIcons.phone,
                            value: lead.phone!,
                            actionIcon: KildeIcons.contacted,
                            actionLabel: 'Llamar',
                            uri: Uri(scheme: 'tel', path: lead.phone!.trim()),
                          ),
                        if ((lead.email ?? '').isNotEmpty)
                          _ContactRow(
                            icon: KildeIcons.mail,
                            value: lead.email!,
                            actionIcon: KildeIcons.mail,
                            actionLabel: 'Escribir',
                            uri: Uri(
                              scheme: 'mailto',
                              path: lead.email!.trim(),
                            ),
                          ),
                      ],
                      if ((lead.originLabel ?? '').isNotEmpty ||
                          (lead.assignedToName ?? '').isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 16,
                          runSpacing: 4,
                          children: [
                            if ((lead.originLabel ?? '').isNotEmpty)
                              _Fact(
                                icon: KildeIcons.link,
                                text: 'Origen: ${lead.originLabel}',
                              ),
                            if ((lead.assignedToName ?? '').isNotEmpty)
                              _Fact(
                                icon: KildeIcons.owner,
                                text: 'Atiende: ${lead.assignedToName}',
                              ),
                          ],
                        ),
                      ],
                    ],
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

class _Initials extends StatelessWidget {
  const _Initials({required this.name, required this.tone});

  final String name;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 56,
      height: 56,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: tone.withValues(alpha: 0.16),
        border: Border.all(color: tone.withValues(alpha: 0.5), width: 1.5),
      ),
      child: Text(
        leadInitials(name),
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: tone,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: muted),
        const SizedBox(width: 5),
        Text(text, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
      ],
    );
  }
}

/// Un dato de contacto con sus botones de acción rápida.
class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.icon,
    required this.value,
    required this.actionIcon,
    required this.actionLabel,
    required this.uri,
  });

  final IconData icon;
  final String value;
  final IconData actionIcon;
  final String actionLabel;
  final Uri uri;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copiado: $value')),
    );
  }

  Future<void> _open(BuildContext context) async {
    final opened = await launchUrl(uri);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo abrir «$actionLabel».')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 10),
        Expanded(
          child: SelectableText(value, style: theme.textTheme.bodyMedium),
        ),
        IconButton(
          tooltip: actionLabel,
          visualDensity: VisualDensity.compact,
          icon: Icon(actionIcon, size: 18),
          onPressed: () => _open(context),
        ),
        IconButton(
          tooltip: 'Copiar',
          visualDensity: VisualDensity.compact,
          icon: const Icon(KildeIcons.copy, size: 18),
          onPressed: () => _copy(context),
        ),
      ],
    );
  }
}
