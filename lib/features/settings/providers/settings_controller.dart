import 'package:flutter/material.dart';
import 'package:nereus_app/core/theme/motion.dart';
import 'package:nereus_app/features/preferences/ui_preferences_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'settings_controller.g.dart';

class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.light,
    this.locale = const Locale('es', 'CL'),
    this.effects = EffectsMode.auto,
  });

  final ThemeMode themeMode;
  final Locale locale;
  final EffectsMode effects;

  AppSettings copyWith({
    ThemeMode? themeMode,
    Locale? locale,
    EffectsMode? effects,
  }) => AppSettings(
    themeMode: themeMode ?? this.themeMode,
    locale: locale ?? this.locale,
    effects: effects ?? this.effects,
  );
}

/// Ajustes de presentación del usuario actual. Viven en
/// `ui_preferences_provider`, por cuenta y no por navegador. Sin preferencia
/// explícita el tema es claro, aunque el sistema operativo esté en oscuro.
@Riverpod(keepAlive: true)
class Settings extends _$Settings {
  static const themeKey = 'theme';
  static const localeKey = 'locale';
  static const effectsKey = 'effects';

  @override
  AppSettings build() {
    final prefs = ref.watch(uiPreferencesProvider);
    final theme = prefs.string(themeKey);
    final locale = prefs.string(localeKey);
    return AppSettings(
      themeMode: switch (theme) {
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => ThemeMode.light,
      },
      locale: locale == 'en' ? const Locale('en') : const Locale('es', 'CL'),
      effects: EffectsMode.parse(prefs.string(effectsKey)),
    );
  }

  /// Devuelve `false` si la API no confirmó el cambio (queda aplicado igual).
  Future<bool> setTheme(ThemeMode mode) async {
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    state = state.copyWith(themeMode: mode);
    return ref.read(uiPreferencesProvider.notifier).set(themeKey, value);
  }

  Future<bool> setLocale(Locale locale) async {
    final value = locale.languageCode == 'en' ? 'en' : 'es_CL';
    state = state.copyWith(locale: locale);
    return ref.read(uiPreferencesProvider.notifier).set(localeKey, value);
  }

  Future<bool> setEffects(EffectsMode mode) async {
    state = state.copyWith(effects: mode);
    return ref.read(uiPreferencesProvider.notifier).set(effectsKey, mode.name);
  }
}
