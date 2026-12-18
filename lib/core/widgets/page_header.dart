import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/breakpoints.dart';
import 'package:nereus_app/core/theme/tokens.dart';

/// Encabezado común de página: título a la izquierda, acciones a la derecha y
/// «Volver» junto al título.
///
/// En pantallas angostas las acciones bajan a una fila propia, alineadas a la
/// derecha, para que el título nunca quede aplastado.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.kicker,
    this.actions = const [],
    this.onBack,
    this.backTooltip = 'Volver',
  });

  final String title;
  final String? subtitle;
  final String? kicker;
  final List<Widget> actions;

  /// Si se entrega, se muestra la flecha Volver pegada al título.
  final VoidCallback? onBack;
  final String backTooltip;

  @override
  Widget build(BuildContext context) {
    final compact = context.isCompact;
    final titles = Expanded(child: _Titles(this, compact: compact));
    final back = onBack == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(right: NereusTokens.spaceXs),
            child: IconButton(
              tooltip: backTooltip,
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_rounded),
            ),
          );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        NereusTokens.spaceMd,
        compact ? NereusTokens.spaceSm : NereusTokens.spaceMd,
        NereusTokens.spaceMd,
        compact ? NereusTokens.spaceSm : NereusTokens.spaceMd,
      ),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [?back, titles],
                ),
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: NereusTokens.spaceSm),
                  _Actions(actions),
                ],
              ],
            )
          : LayoutBuilder(
              builder: (context, box) => Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ?back,
                  titles,
                  if (actions.isNotEmpty) ...[
                    const SizedBox(width: NereusTokens.spaceMd),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: box.maxWidth * 0.6),
                      child: _Actions(actions),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions(this.actions);

  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: NereusTokens.spaceSm,
      runSpacing: NereusTokens.spaceSm,
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: actions,
    );
  }
}

class _Titles extends StatelessWidget {
  const _Titles(this.header, {required this.compact});

  final PageHeader header;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? NereusTokens.darkMuted : NereusTokens.inkMuted;
    final kicker = header.kicker;
    final subtitle = header.subtitle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (kicker != null && kicker.isNotEmpty) ...[
          Text(
            kicker.toUpperCase(),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 2,
              color: muted,
            ),
          ),
          const SizedBox(height: 2),
        ],
        Text(
          header.title,
          style: (compact ? text.titleLarge : text.headlineMedium)?.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: -0.5,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        if (subtitle != null && subtitle.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: text.bodyMedium,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );
  }
}
