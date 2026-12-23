import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/preferences/ui_prefs_feedback.dart';
import 'package:nereus_app/features/preferences/ui_preferences_provider.dart';

const stromSection = 'Strøm — Operaciones';

/// Secciones abiertas o cerradas, por usuario: entradas "+Sección" o "-Sección".
const _prefsKey = 'ui.shell.sections';

typedef ShellSectionsBuilder = Widget Function(
  BuildContext context,
  bool Function(String section) isOpen,
  void Function(String section) toggle,
);

/// Qué secciones del menú están abiertas. Recuerda lo que el usuario abre o
/// cierra; la sección de la ruta actual se abre al llegar y "Hoy" parte abierta.
class ShellSections extends ConsumerStatefulWidget {
  const ShellSections({
    super.key,
    required this.activeSection,
    required this.builder,
  });

  final String? activeSection;
  final ShellSectionsBuilder builder;

  @override
  ConsumerState<ShellSections> createState() => _ShellSectionsState();
}

class _ShellSectionsState extends ConsumerState<ShellSections> {
  final _saved = <String, bool>{};

  /// El usuario cerró la sección en la que está.
  var _activeClosed = false;

  bool _applied = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _applyStored(ref.read(uiPreferencesProvider));
    });
  }

  @override
  void didUpdateWidget(ShellSections oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeSection != widget.activeSection) _activeClosed = false;
  }

  /// Aplica lo guardado de esta cuenta una sola vez, cuando ya llegó.
  void _applyStored(UiPrefsState prefs) {
    if (_applied) return;
    final entries = prefs.stringList(_prefsKey);
    if (entries == null && !prefs.remoteLoaded) return;
    _applied = true;
    if (entries == null || entries.isEmpty) return;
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
    _applied = true;
    final saved = await ref.read(uiPreferencesProvider.notifier).set(_prefsKey, [
      for (final entry in _saved.entries)
        '${entry.value ? '+' : '-'}${entry.key}',
    ]);
    if (!saved && mounted) showPrefsSaveError(context);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<UiPrefsState>(
      uiPreferencesProvider,
      (_, next) => _applyStored(next),
    );
    return widget.builder(
      context,
      _isOpen,
      (section) => unawaited(_toggle(section)),
    );
  }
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
