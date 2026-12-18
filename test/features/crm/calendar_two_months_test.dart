import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_calendar.dart';
import 'package:nereus_app/features/crm/presentation/prospectos_screen.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

Future<List<({String from, String to})>> _pumpCalendar(
  WidgetTester tester,
  double width,
) async {
  tester.view
    ..physicalSize = Size(width, 900)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final queries = <({String from, String to})>[];

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        leadsProvider.overrideWith((ref, range) async => <LeadItem>[]),
        calendarEventsProvider.overrideWith((ref, q) async {
          queries.add((from: q.from, to: q.to));
          return <LeadCalendarEvent>[];
        }),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const ProspectosScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Calendario').first);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Calendario').first);
  await tester.pumpAndSettle();
  return queries;
}

int _days(String from, String to) =>
    DateTime.parse(to).difference(DateTime.parse(from)).inDays + 1;

void main() {
  testWidgets('en escritorio muestra dos meses con un solo pedido <= 62 días', (
    tester,
  ) async {
    final queries = await _pumpCalendar(tester, 1440);
    expect(tester.takeException(), isNull);
    // Un pedido cubre el mes seleccionado y el siguiente.
    final last = queries.last;
    expect(last.from.endsWith('-01'), isTrue);
    expect(_days(last.from, last.to), inInclusiveRange(59, 62));
    expect(find.textContaining('enero'), findsWidgets);
    expect(find.textContaining('diciembre'), findsWidgets);
  });

  testWidgets('en móvil muestra un mes y pide solo ese mes', (tester) async {
    final queries = await _pumpCalendar(tester, 390);
    expect(tester.takeException(), isNull);
    final last = queries.last;
    expect(last.from.endsWith('-01'), isTrue);
    expect(
      last.to.endsWith('-31') ||
          last.to.endsWith('-30') ||
          last.to.endsWith('-28') ||
          last.to.endsWith('-29'),
      isTrue,
    );
    expect(find.textContaining('enero'), findsNothing);
  });
}
