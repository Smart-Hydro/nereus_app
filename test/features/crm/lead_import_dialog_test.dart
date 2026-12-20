// Listas de prueba pequeñas: no hace falta const en cada literal.
// ignore_for_file: prefer_const_literals_to_create_immutables
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/crm/data/crm_repository.dart';
import 'package:nereus_app/features/crm/domain/lead_import.dart';
import 'package:nereus_app/features/crm/presentation/lead_import_dialog.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

class _Repo extends CrmRepository {
  _Repo() : super(dio: Dio());

  final calls = <bool>[];

  @override
  Future<LeadImportReport> importLeads({
    required String name,
    required List<int> bytes,
    required bool dryRun,
  }) async {
    calls.add(dryRun);
    return LeadImportReport.fromJson({
      'dry_run': dryRun,
      'total': 4,
      if (dryRun) 'to_create': 2 else 'created': 2,
      'duplicates': 1,
      'errors': 1,
      'rows': [
        {'row': 2, 'name': 'Ana', 'status': 'ok', 'warnings': <String>[]},
        {
          'row': 3,
          'name': 'Beto',
          'status': 'duplicate',
          'message': 'Ya existe.',
          'warnings': <String>[],
        },
        {
          'row': 4,
          'name': '',
          'status': 'error',
          'message': 'Falta el nombre.',
          'warnings': <String>[],
        },
      ],
    });
  }
}

void main() {
  testWidgets('sube, muestra la vista previa y confirma', (tester) async {
    final repo = _Repo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          crmRepositoryProvider.overrideWithValue(repo),
          leadImportPickerProvider.overrideWithValue(
            () async => (name: 'p.xlsx', bytes: Uint8List.fromList([1])),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showLeadImportDialog(context),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Descargar plantilla (.xlsx)'), findsOneWidget);
    expect(
      find.textContaining('Solo el nombre es obligatorio'),
      findsOneWidget,
    );

    await tester.tap(find.text('Elegir archivo'));
    await tester.pumpAndSettle();
    expect(repo.calls, [true]);
    expect(find.text('Se crearán'), findsOneWidget);
    expect(find.textContaining('Fila 4: '), findsOneWidget);
    expect(find.text('Importar 2 prospectos'), findsOneWidget);

    await tester.tap(find.text('Importar 2 prospectos'));
    await tester.pumpAndSettle();
    expect(repo.calls, [true, false]);
    expect(find.text('Se importaron 2 prospectos'), findsOneWidget);
    expect(find.text('Cerrar'), findsOneWidget);
  });
}
