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

  testWidgets(
    'Esfuerzo por cliente: el detalle muestra las acciones contadas',
    (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(1440, 1400)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final today = DateTime.now();
      final day =
          '${today.year}-${today.month.toString().padLeft(2, '0')}-'
          '${today.day.toString().padLeft(2, '0')}';
      LeadCalendarEvent event(String id, String type, String title) =>
          LeadCalendarEvent.fromJson({
            'id': id,
            'type': type,
            'title': title,
            'date': day,
            'datetime': '${day}T10:00:00',
            'lead_id': 'l1',
            'lead_name': 'Ana',
            'assigned_to_name': 'Diego Soto',
            'done': type != 'requirement',
          });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            leadsProvider.overrideWith(
              (ref, range) async => const [
                LeadItem(id: 'l1', firstName: 'Ana'),
              ],
            ),
            calendarEventsProvider.overrideWith(
              (ref, q) async => [
                event(
                  '1',
                  'requirement',
                  'Requerimiento: primer requerimiento',
                ),
                event('2', 'contact', 'Contacto: Llamada'),
                event('3', 'activity', 'Reunión de negociación'),
              ],
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const ProspectosScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Calendario').first);
      await tester.pumpAndSettle();

      expect(find.text('3 acciones'), findsOneWidget);
      await tester.tap(find.text('3 acciones'));
      await tester.pumpAndSettle();
      // Las tres acciones contadas aparecen en el detalle, no solo el requerimiento.
      expect(
        find.text('1 requerimiento · 1 contacto · 1 actividad'),
        findsOneWidget,
      );
      expect(find.text('Requerimiento: primer requerimiento'), findsWidgets);
      expect(find.text('Contacto: Llamada'), findsWidgets);
      expect(find.text('Reunión de negociación'), findsWidgets);
    },
  );
}
