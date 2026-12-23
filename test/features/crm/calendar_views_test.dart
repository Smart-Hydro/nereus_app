import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_calendar.dart';
import 'package:nereus_app/features/crm/presentation/calendar/calendar_google_notice.dart';
import 'package:nereus_app/features/crm/presentation/prospectos_screen.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';
import 'package:nereus_app/features/google/google_calendar.dart';

String _iso(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

Future<void> _pump(
  WidgetTester tester,
  double width, {
  Object? googleError,
}) async {
  tester.view
    ..physicalSize = Size(width, 900)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final now = DateTime.now();
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, __) => const ProspectosScreen()),
      GoRoute(
        path: '/profile',
        builder: (_, __) => const Scaffold(body: Text('PERFIL')),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        leadsProvider.overrideWith((ref, range) async => <LeadItem>[]),
        calendarEventsProvider.overrideWith(
          (ref, q) async => [
            LeadCalendarEvent.fromJson({
              'id': 'e1',
              'type': 'contact',
              'title': 'Llamada con Ana',
              'date': _iso(now),
              'datetime': '${_iso(now)}T10:30:00',
            }),
          ],
        ),
        googleCalendarsProvider.overrideWith(
          (ref) => googleError != null
              ? Future<GoogleCalendarState>.error(googleError)
              : Future.value(const GoogleCalendarState()),
        ),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light(),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Calendario').first);
  await tester.tap(find.text('Calendario').first);
  await tester.pumpAndSettle();
}

void main() {
  for (final width in [1440.0, 1024.0, 390.0, 320.0]) {
    testWidgets('las cuatro vistas no desbordan a ${width.toInt()} px', (
      tester,
    ) async {
      await _pump(tester, width);
      for (final label in ['Día', 'Semana', 'Mes', 'Agenda']) {
        await tester.tap(
          find.descendant(
            of: find.byKey(const ValueKey('calendar-scope')),
            matching: find.text(label),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$label a $width');
      }
      await tester.tap(find.byKey(const ValueKey('calendar-today')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Google no conectado: aviso claro y sin JSON crudo', (
    tester,
  ) async {
    const error = ApiError(
      message: '{"detail":"x","code":"google_not_connected"}',
      statusCode: 409,
      code: 'google_not_connected',
    );
    await _pump(tester, 1440, googleError: error);
    expect(find.byKey(const ValueKey('calendar-google-notice')), findsOne);
    expect(find.text('Google no está conectado'), findsOneWidget);
    expect(find.textContaining('google_not_connected'), findsNothing);
    expect(find.textContaining('{'), findsNothing);
    await tester.tap(find.text('Conectar Google'));
    await tester.pumpAndSettle();
    expect(find.text('PERFIL'), findsOneWidget);
  });

  testWidgets('Google con error genérico: aviso con reintentar', (
    tester,
  ) async {
    await _pump(
      tester,
      390,
      googleError: DioException(
        requestOptions: RequestOptions(),
      ),
    );
    expect(
      find.text('No pudimos cargar tus calendarios de Google'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('calendar-retry-google')), findsOne);
  });

  test('CalendarGoogleIssue cubre los tres estados', () {
    expect(CalendarGoogleIssue.values, hasLength(3));
  });
}
