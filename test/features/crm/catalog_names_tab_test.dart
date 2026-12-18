import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/presentation/catalog_names_tab.dart';

void main() {
  Future<List<String>> pump(
    WidgetTester tester, {
    required bool canManage,
  }) async {
    final log = <String>[];
    final rows = <NamedEntry>[(id: '1', name: 'Agrícola')];
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: CatalogNamesTab(
              noun: 'sector',
              canManage: canManage,
              snap: AsyncValue.data(List.of(rows)),
              onRetry: () {},
              onCreate: (name) async {
                log.add('crear $name');
                setState(() => rows.add((id: '2', name: name)));
              },
              onRename: (id, name) async => log.add('renombrar $id $name'),
              onDelete: (id) async {
                log.add('quitar $id');
                setState(() => rows.removeWhere((r) => r.id == id));
              },
            ),
          ),
        ),
      ),
    );
    return log;
  }

  testWidgets('el líder crea, renombra y quita', (tester) async {
    final log = await pump(tester, canManage: true);
    await tester.tap(find.text('Nuevo sector'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Minería');
    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();
    expect(find.text('Minería'), findsOneWidget);

    await tester.tap(find.byTooltip('Renombrar').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Agro');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Quitar').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quitar').last);
    await tester.pumpAndSettle();
    expect(find.text('Minería'), findsNothing);
    expect(log, ['crear Minería', 'renombrar 1 Agro', 'quitar 2']);
  });

  testWidgets('quien no gestiona solo ve la lista', (tester) async {
    await pump(tester, canManage: false);
    expect(find.text('Agrícola'), findsOneWidget);
    expect(find.text('Nuevo sector'), findsNothing);
    expect(find.byTooltip('Renombrar'), findsNothing);
  });
}
