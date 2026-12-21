import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/features/feedback/presentation/feedback_center.dart';

void main() {
  testWidgets('el botón de soporte se puede pulsar con un modal abierto', (
    tester,
  ) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) => handler.resolve(
            Response<dynamic>(
              requestOptions: options,
              statusCode: 200,
              data: {'items': <Object>[], 'can_manage': false},
            ),
          ),
        ),
      );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dioProvider.overrideWithValue(dio),
          dataModeProvider.overrideWithValue(NereusDataMode.yggdra),
        ],
        child: MaterialApp(
          navigatorKey: navigatorKey,
          builder: (context, child) => FeedbackLauncher(
            navigatorKey: navigatorKey,
            screen: () => '/prueba',
            visible: true,
            bottomInset: 0,
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => const AlertDialog(title: Text('Modal ajeno')),
                ),
                child: const Text('Abrir modal'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir modal'));
    await tester.pumpAndSettle();
    expect(find.text('Modal ajeno'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('feedback-launcher')));
    for (var n = 0; n < 50; n++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.text('Feedback y soporte').evaluate().isNotEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    await tester.pumpAndSettle();
    expect(find.text('Feedback y soporte'), findsOneWidget);
    expect(find.text('Nuevo reporte'), findsOneWidget);
  });
}
