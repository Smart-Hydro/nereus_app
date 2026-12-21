import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/theme/glass.dart';
import 'package:nereus_app/core/theme/motion.dart';
import 'package:nereus_app/core/theme/tokens.dart';
import 'package:nereus_app/features/preferences/ui_prefs_feedback.dart';
import 'package:nereus_app/features/preferences/ui_preferences_provider.dart';
import 'package:nereus_app/features/settings/providers/settings_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Ajustes')),
      body: ListView(
        padding: const EdgeInsets.all(NereusTokens.spaceMd),
        children: [
          if (ref.watch(uiPrefsPendingSyncProvider))
            const Padding(
              padding: EdgeInsets.only(bottom: NereusTokens.spaceMd),
              child: Text(
                'Hay cambios guardados solo en este navegador; se reintentarán al cargar la sesión.',
              ),
            ),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Tema'),
                RadioGroup<ThemeMode>(
                  groupValue: settings.themeMode,
                  onChanged: (value) {
                    if (value != null) {
                      unawaited(
                        _report(
                          context,
                          ref.read(settingsProvider.notifier).setTheme(value),
                        ),
                      );
                    }
                  },
                  child: const Column(
                    children: [
                      RadioListTile<ThemeMode>(
                        value: ThemeMode.system,
                        title: Text('Sistema'),
                      ),
                      RadioListTile<ThemeMode>(
                        value: ThemeMode.light,
                        title: Text('Claro'),
                      ),
                      RadioListTile<ThemeMode>(
                        value: ThemeMode.dark,
                        title: Text('Oscuro'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Idioma'),
                RadioGroup<Locale>(
                  groupValue: settings.locale,
                  onChanged: (value) {
                    if (value != null) {
                      unawaited(
                        _report(
                          context,
                          ref.read(settingsProvider.notifier).setLocale(value),
                        ),
                      );
                    }
                  },
                  child: const Column(
                    children: [
                      RadioListTile<Locale>(
                        value: Locale('es', 'CL'),
                        title: Text('Español (Chile)'),
                      ),
                      RadioListTile<Locale>(
                        value: Locale('en'),
                        title: Text('English'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Efectos de movimiento'),
                const SizedBox(height: 4),
                Text(
                  'Ondas, transiciones y brillo de carga. Desactívalos si tu '
                  'equipo va lento.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                RadioGroup<EffectsMode>(
                  groupValue: settings.effects,
                  onChanged: (value) {
                    if (value != null) {
                      unawaited(
                        _report(
                          context,
                          ref.read(settingsProvider.notifier).setEffects(value),
                        ),
                      );
                    }
                  },
                  child: const Column(
                    children: [
                      RadioListTile<EffectsMode>(
                        value: EffectsMode.auto,
                        title: Text(
                          'Automático (respeta "reducir movimiento")',
                        ),
                      ),
                      RadioListTile<EffectsMode>(
                        value: EffectsMode.on,
                        title: Text('Siempre activos'),
                      ),
                      RadioListTile<EffectsMode>(
                        value: EffectsMode.off,
                        title: Text('Desactivados'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _report(BuildContext context, Future<bool> save) async {
  if (!await save && context.mounted) showPrefsSaveError(context);
}
