import 'package:flutter/material.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/motion.dart';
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

@Riverpod(keepAlive: true)
class Settings extends _$Settings {
  static const themeKey = 'settings.theme';
  static const localeKey = 'settings.locale';
  static const effectsKey = 'settings.effects';

  @override
  AppSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final theme = prefs.getString(themeKey);
    final locale = prefs.getString(localeKey) ?? 'es_CL';
    return AppSettings(
      themeMode: switch (theme) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => ThemeMode.light,
      },
      locale: locale.startsWith('en')
          ? const Locale('en')
          : const Locale('es', 'CL'),
      effects: EffectsMode.parse(prefs.getString(effectsKey)),
    );
  }

  Future<void> setTheme(ThemeMode mode) async {
    await ref.read(sharedPreferencesProvider).setString(
      themeKey,
      switch (mode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      },
    );
    state = state.copyWith(themeMode: mode);
  }

  Future<void> setLocale(Locale locale) async {
    await ref
        .read(sharedPreferencesProvider)
        .setString(
          localeKey,
          locale.countryCode == null
              ? locale.languageCode
              : '${locale.languageCode}_${locale.countryCode}',
        );
    state = state.copyWith(locale: locale);
  }

  Future<void> setEffects(EffectsMode mode) async {
    await ref.read(sharedPreferencesProvider).setString(effectsKey, mode.name);
    state = state.copyWith(effects: mode);
  }
}
