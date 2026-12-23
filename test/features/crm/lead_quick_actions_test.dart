import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/lead_links.dart';
import 'package:nereus_app/features/crm/presentation/lead_quick_actions.dart';

Widget _app(LeadItem lead, {bool canWrite = true}) => ProviderScope(
  child: MaterialApp(
    home: Scaffold(
      body: LeadQuickActions(lead: lead, canWrite: canWrite),
    ),
  ),
);

bool _enabled(WidgetTester tester, String tooltip) =>
    tester
        .widget<IconButton>(find.widgetWithIcon(IconButton, _icons[tooltip]!))
        .onPressed !=
    null;

const _icons = {
  'Llamar': Icons.call_outlined,
  'WhatsApp': Icons.chat_outlined,
  'Correo': Icons.mail_outline_rounded,
  'Reunión': Icons.video_call_outlined,
  'Google': Icons.cloud_upload_outlined,
};

void main() {
  final full = LeadItem(
    id: 'l1',
    createdAt: DateTime(2026),
    firstName: 'Ana',
    phone: '987654321',
    email: 'ana@agro.cl',
    score: 0,
  );

  testWidgets('con teléfono y correo, todo queda disponible', (tester) async {
    await tester.pumpWidget(_app(full));
    for (final key in _icons.keys) {
      expect(_enabled(tester, key), isTrue, reason: key);
    }
  });

  testWidgets('sin datos se apagan llamar, WhatsApp y correo', (tester) async {
    final empty = LeadItem(
      id: 'l2',
      createdAt: DateTime(2026),
      firstName: 'Sin datos',
      score: 0,
    );
    await tester.pumpWidget(_app(empty));
    expect(_enabled(tester, 'Llamar'), isFalse);
    expect(_enabled(tester, 'WhatsApp'), isFalse);
    expect(_enabled(tester, 'Correo'), isFalse);
    expect(_enabled(tester, 'Reunión'), isTrue);
  });

  testWidgets('sin permiso de escritura no envía correo ni agenda', (
    tester,
  ) async {
    await tester.pumpWidget(_app(full, canWrite: false));
    expect(_enabled(tester, 'Llamar'), isTrue);
    expect(_enabled(tester, 'WhatsApp'), isTrue);
    expect(_enabled(tester, 'Correo'), isFalse);
    expect(_enabled(tester, 'Reunión'), isFalse);
  });

  testWidgets('«Guardar en Google» solo si aún no está vinculado', (
    tester,
  ) async {
    await tester.pumpWidget(_app(full));
    expect(find.byTooltip('Guardar en Google Contactos'), findsOneWidget);

    final linked = LeadItem(
      id: 'l3',
      createdAt: DateTime(2026),
      firstName: 'Ana',
      phone: '987654321',
      links: const LeadLinks(googleContactId: 'people/c1'),
      score: 0,
    );
    await tester.pumpWidget(_app(linked));
    expect(find.byTooltip('Guardar en Google Contactos'), findsNothing);

    await tester.pumpWidget(_app(full, canWrite: false));
    expect(find.byTooltip('Guardar en Google Contactos'), findsNothing);
  });

  testWidgets('la reunión abre el diálogo con el prospecto', (tester) async {
    await tester.pumpWidget(_app(full));
    await tester.tap(find.byTooltip('Agendar reunión con Meet'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Reunión · Ana'), findsOneWidget);
  });
}
