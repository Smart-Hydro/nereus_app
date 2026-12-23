import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/widgets/nereus_table.dart';
import 'package:nereus_app/features/preferences/ui_preferences_provider.dart';

class _FixedPrefs extends UiPreferences {
  _FixedPrefs(this.saved, this.values);
  final List<(String, Object?)> saved;
  final Map<String, Object?> values;

  @override
  UiPrefsState build() => UiPrefsState(
    userId: 7,
    values: values,
    remoteLoaded: true,
  );

  @override
  Future<bool> set(String key, Object? value) async {
    saved.add((key, value));
    state = state.copyWith(values: {...state.values, key: value});
    return true;
  }
}

const _columns = [
  NereusColumn<Map<String, String>>(
    id: 'a',
    label: 'Columna A',
    cell: _cellA,
  ),
  NereusColumn<Map<String, String>>(
    id: 'b',
    label: 'Columna B',
    cell: _cellB,
  ),
];

String _cellA(Map<String, String> r) => r['a'] ?? '';
String _cellB(Map<String, String> r) => r['b'] ?? '';

Future<List<(String, Object?)>> _pump(
  WidgetTester tester, {
  required Map<String, Object?> values,
}) async {
  final saved = <(String, Object?)>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        uiPreferencesProvider.overrideWith(() => _FixedPrefs(saved, values)),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: NereusTable<Map<String, String>>(
            columns: _columns,
            rows: const [
              {'a': 'uno', 'b': 'dos'},
            ],
            onRowTap: (_) {},
            tableKey: 'prueba',
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return saved;
}

void main() {
  testWidgets('aplica las columnas ocultas guardadas de la cuenta', (
    tester,
  ) async {
    await _pump(
      tester,
      values: {
        'table.prueba.hidden': ['b'],
      },
    );
    expect(find.text('COLUMNA A'), findsOneWidget);
    expect(find.text('COLUMNA B'), findsNothing);
  });

  testWidgets('ocultar una columna la guarda por clave de tabla', (
    tester,
  ) async {
    final saved = await _pump(tester, values: const {});
    expect(find.text('COLUMNA B'), findsWidgets);

    await tester.tap(find.byIcon(Icons.view_column_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Columna B').last);
    await tester.pumpAndSettle();

    expect(saved.single.$1, 'table.prueba.hidden');
    expect(saved.single.$2, ['b']);
  });

  testWidgets('nunca deja la tabla sin columnas visibles', (tester) async {
    await _pump(
      tester,
      values: {
        'table.prueba.hidden': ['a', 'b'],
      },
    );
    // Se aplica solo hasta dejar una columna visible.
    expect(find.text('COLUMNA A'), findsNothing);
    expect(find.text('COLUMNA B'), findsWidgets);
  });
}
