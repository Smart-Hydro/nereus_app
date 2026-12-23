import 'package:golden_toolkit/golden_toolkit.dart';
import 'package:nereus_app/features/crm/presentation/kilde_quotes_screen.dart';
import 'package:nereus_app/features/crm/presentation/kilde_screens.dart';
import 'package:nereus_app/features/org/presentation/team_directory.dart';
import 'package:nereus_app/features/crm/presentation/opportunity_screen.dart';
import 'package:nereus_app/features/crm/presentation/pipeline_screen.dart';
import 'package:nereus_app/features/crm/presentation/prospectos_screen.dart';

import 'kilde_golden_harness.dart';

/// Red de seguridad visual de las pantallas Kilde con datos fixture.
/// Para regenerar: `flutter test --update-goldens test/features/crm/goldens`.
void main() {
  testGoldens('pipeline', (tester) async {
    await expectKildeGolden(tester, 'pipeline', const PipelineScreen());
  });
  testGoldens('pipeline indicadores', (tester) async {
    await expectKildeGolden(
      tester,
      'pipeline_indicadores',
      const PipelineScreen(vista: 'indicadores'),
    );
  });
  testGoldens('pipeline calendario', (tester) async {
    await expectKildeGolden(
      tester,
      'pipeline_calendario',
      const PipelineScreen(vista: 'calendario'),
    );
  });
  testGoldens('pipeline agenda', (tester) async {
    await expectKildeGolden(
      tester,
      'pipeline_agenda',
      const PipelineScreen(vista: 'agenda'),
    );
  });
  testGoldens('prospectos', (tester) async {
    await expectKildeGolden(tester, 'prospectos', const ProspectosScreen());
  });
  testGoldens('cotizaciones', (tester) async {
    await expectKildeGolden(tester, 'cotizaciones', const KildeQuotesScreen());
  });
  testGoldens('oportunidad', (tester) async {
    await expectKildeGolden(
      tester,
      'oportunidad',
      const OpportunityScreen(opportunityId: 'opp-3'),
    );
  });
  testGoldens('indicadores', (tester) async {
    await expectKildeGolden(
      tester,
      'indicadores',
      const KildeIndicatorsScreen(),
    );
  });
  testGoldens('equipo', (tester) async {
    await expectKildeGolden(tester, 'equipo', const TeamScreen());
  });
  testGoldens('consultas', (tester) async {
    await expectKildeGolden(tester, 'consultas', const KildeRfiScreen());
  });
  testGoldens('renovaciones', (tester) async {
    await expectKildeGolden(
      tester,
      'renovaciones',
      const KildeRenewalsScreen(),
    );
  });
  testGoldens('motivos', (tester) async {
    await expectKildeGolden(
      tester,
      'motivos',
      const KildeLostReasonsScreen(),
    );
  });
}
