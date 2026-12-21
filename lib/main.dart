import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:nereus_app/app.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/config/missing_api_base_app.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/widgets/fluid_background.dart';
import 'package:nereus_app/features/alerts/data/alert_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (AppConfig.fromEnvironment().missingApiBase) {
    runApp(const MissingApiBaseApp());
    return;
  }
  usePathUrlStrategy();
  // El shader del fondo carga en paralelo con el resto del arranque.
  FluidBackground.preload();
  final prefs = await SharedPreferences.getInstance();
  final notifications = AlertNotifications();
  await notifications.init();
  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const NereusApp(),
    ),
  );
}
