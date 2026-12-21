import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/crm/data/lead_company_repository.dart';
import 'package:nereus_app/features/crm/domain/lead_links.dart';
import 'package:nereus_app/features/crm/presentation/survey_plant_ask.dart';
import 'package:nereus_app/features/crm/providers/lead_company_providers.dart';

const _manyPlants = ApiError(
  message: 'La empresa tiene varias plantas. Elige una.',
  statusCode: 400,
  fields: {
    'plant': ['La empresa tiene varias plantas. Elige una.'],
  },
);

class _Companies extends LeadCompanyRepository {
  _Companies() : super(dio: Dio());

  @override
  Future<List<PlantOption>> plants(String clientId) async => const [
    PlantOption(id: 'p1', name: 'Planta Norte'),
    PlantOption(id: 'p2', name: 'Planta Sur'),
  ];
}

Future<void> _host(
  WidgetTester tester,
  Future<void> Function(BuildContext) onTap,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        leadCompanyRepositoryProvider.overrideWithValue(_Companies()),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => onTap(context),
              child: const Text('Registrar'),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('con varias plantas pregunta cuál y reintenta con ella', (
    tester,
  ) async {
    final calls = <String?>[];
    String? result;
    await _host(tester, (context) async {
      result = await openWithPlantAsk<String>(
        context,
        clientId: 'c1',
        open: (plantId) async {
          calls.add(plantId);
          if (plantId == null) throw _manyPlants;
          return 'survey-$plantId';
        },
      );
    });
    await tester.tap(find.text('Registrar'));
    await tester.pumpAndSettle();
    expect(find.text('¿De qué planta es el levantamiento?'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<String?>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Planta Sur').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Registrar'));
    await tester.pumpAndSettle();

    expect(calls, [null, 'p2']);
    expect(result, 'survey-p2');
  });

  testWidgets('si cancela no registra nada', (tester) async {
    final calls = <String?>[];
    var returned = 'pendiente';
    await _host(tester, (context) async {
      final value = await openWithPlantAsk<String>(
        context,
        clientId: 'c1',
        open: (plantId) async {
          calls.add(plantId);
          throw _manyPlants;
        },
      );
      returned = '$value';
    });
    await tester.tap(find.text('Registrar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(calls, [null]);
    expect(returned, 'null');
  });

  testWidgets('otros errores no abren el selector', (tester) async {
    Object? thrown;
    await _host(tester, (context) async {
      try {
        await openWithPlantAsk<String>(
          context,
          clientId: 'c1',
          open: (_) async => throw const ApiError(message: 'Otro error'),
        );
      } on ApiError catch (error) {
        thrown = error;
      }
    });
    await tester.tap(find.text('Registrar'));
    await tester.pumpAndSettle();
    expect(find.text('¿De qué planta es el levantamiento?'), findsNothing);
    expect(thrown, isA<ApiError>());
  });
}
