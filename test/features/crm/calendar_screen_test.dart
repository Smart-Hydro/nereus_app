import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_calendar.dart';
import 'package:nereus_app/features/crm/presentation/prospectos_screen.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

void main() {
  for (final width in [1440.0, 390.0]) {
    testWidgets('calendario carga y muestra eventos a $width', (tester) async {
      tester.view
        ..physicalSize = Size(width, 900)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final pending = Completer<List<LeadCalendarEvent>>();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            leadsProvider.overrideWith((ref, range) async => <LeadItem>[]),
            calendarEventsProvider.overrideWith((ref, q) => pending.future),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const ProspectosScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Calendario').first);
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull, reason: 'cargando');

      pending.complete(const <LeadCalendarEvent>[]);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'con datos');
    });
  }
}
