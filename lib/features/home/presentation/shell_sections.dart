import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const stromSection = 'Strøm — Operaciones';

const _prefsKey = 'shell.sections';

typedef ShellSectionsBuilder =
    Widget Function(
      BuildContext context,
      bool Function(String section) isOpen,
      void Function(String section) toggle,
    );

/// Qué secciones del menú están abiertas. Recuerda lo que el usuario abre o
/// cierra; la sección de la ruta actual se abre al llegar y "Hoy" parte abierta.
class ShellSections extends StatefulWidget {
  const ShellSections({
    super.key,
    required this.activeSection,
    required this.builder,
  });

  final String? activeSection;
  final ShellSectionsBuilder builder;

  @override
  State<ShellSections> createState() => _ShellSectionsState();
}

class _ShellSectionsState extends State<ShellSections> {
  final _saved = <String, bool>{};

  /// El usuario cerró la sección en la que está.
  var _activeClosed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(ShellSections oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeSection != widget.activeSection) _activeClosed = false;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final entries = prefs.getStringList(_prefsKey) ?? const [];
    if (!mounted || entries.isEmpty) return;
    setState(() {
      for (final entry in entries) {
        final open = entry.startsWith('+');
        // Lo tocado mientras cargaba manda sobre lo guardado.
        _saved.putIfAbsent(entry.substring(1), () => open);
      }
    });
  }

  bool _isOpen(String section) {
    if (section == widget.activeSection) return !_activeClosed;
    return _saved[section] ?? section == 'Hoy';
  }

  Future<void> _toggle(String section) async {
    final open = !_isOpen(section);
    setState(() {
      _saved[section] = open;
      if (section == widget.activeSection) _activeClosed = !open;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefsKey, [
      for (final entry in _saved.entries)
        '${entry.value ? '+' : '-'}${entry.key}',
    ]);
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _isOpen, (section) => unawaited(_toggle(section)));
}

/// Encabezado táctil de una sección contraíble.
class ShellSectionHeader extends StatelessWidget {
  const ShellSectionHeader({
    super.key,
    required this.section,
    required this.open,
    required this.onTap,
  });

  final String section;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? NereusTokens.darkMuted : NereusTokens.inkMuted;
    final strom = section == stromSection;
    final amber = NereusTokens.readable(context, NereusTokens.amber);
    return Semantics(
      button: true,
      expanded: open,
      child: InkWell(
        borderRadius: BorderRadius.circular(NereusTokens.radiusSm),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 36),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        strom ? section : section.toUpperCase(),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: muted,
                          fontSize: strom ? 12.5 : 10.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: strom ? 0 : 1.4,
                        ),
                      ),
                      if (strom)
                        Text(
                          'En desarrollo',
                          style: TextStyle(
                            color: amber,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(
                  open ? Icons.expand_less : Icons.expand_more,
                  size: 16,
                  color: muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
