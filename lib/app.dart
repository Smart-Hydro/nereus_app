import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nereus_app/core/routing/app_router.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/core/theme/breakpoints.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/feedback/presentation/feedback_center.dart';
import 'package:nereus_app/features/home/presentation/home_shell.dart'
    show breadcrumbsFor;
import 'package:nereus_app/core/theme/motion.dart';
import 'package:nereus_app/features/settings/providers/settings_controller.dart';
import 'package:nereus_app/l10n/app_localizations.dart';

class NereusApp extends ConsumerWidget {
  const NereusApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final settings = ref.watch(settingsProvider);
    return MaterialApp.router(
      title: 'Nereus',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.themeMode,
      locale: settings.locale,
      routerConfig: router,
      builder: (context, child) {
        final session = ref.watch(sessionProvider).value;
        final phone =
            context.breakpoint == NereusBreakpoint.compact ||
            context.breakpoint == NereusBreakpoint.medium;
        return MotionScope(
          mode: settings.effects,
          child: FeedbackLauncher(
            navigatorKey: rootNavigatorKey,
            screen: () => breadcrumbsFor(
              router.routeInformationProvider.value.uri.path,
            ).join(' / '),
            visible:
                session != null &&
                session.isAuthenticated &&
                !session.needsBranch,
            bottomInset: phone ? 72 : 0,
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
