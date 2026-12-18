import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_toolkit/golden_toolkit.dart';
import 'package:nereus_app/features/fichas/domain/ficha_models.dart';
import 'package:nereus_app/features/fichas/providers/fichas_provider.dart';
import 'package:nereus_app/core/cache/read_cache.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/auth/domain/session_models.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/data/fixture_crm_repository.dart';
import 'package:nereus_app/features/crm/domain/nubox_import.dart';
import 'package:nereus_app/features/crm/presentation/nubox_import_dialog.dart';
import 'package:nereus_app/features/crm/presentation/opportunity_screen.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

import 'kilde_golden_harness.dart';

/// Ficha de la oportunidad con el botón "Subir cotización (PDF)" y la
/// revisión de la cotización de Nubox, en los tres tamaños de referencia.
/// Para regenerar: `flutter test --update-goldens test/features/crm/goldens`.
void main() {
  for (final device in kildeGoldenDevices) {
    testGoldens('importar Nubox ${device.name}', (tester) async {
      await tester.binding.setSurfaceSize(device.size);
      tester.view.physicalSize = device.size;
      tester.view.devicePixelRatio = 1;
      addTearDown(() async {
        tester.view.reset();
        await tester.binding.setSurfaceSize(null);
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            readCacheProvider.overrideWithValue(ReadCache.memory()),
            crmRepositoryProvider.overrideWithValue(FixtureCrmRepository()),
            sessionProvider.overrideWith(_ExecSession.new),
            levantamientosProvider.overrideWith(
              (ref) async => const [
                Levantamiento(id: 'sv-opp-3', title: 'L', isCompleted: true),
              ],
            ),
            nuboxPdfPickerProvider.overrideWithValue(
              () async => NuboxPdf(
                name: 'cotizacion_901.pdf',
                bytes: utf8.encode('%PDF'),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            debugShowCheckedModeBanner: false,
            home: const Scaffold(
              body: OpportunityScreen(opportunityId: 'opp-3'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final upload = find.text('Subir cotización (PDF)');
      await tester.scrollUntilVisible(
        upload,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await screenMatchesGolden(
        tester,
        'oportunidad_cotizacion.${device.name}',
      );

      await tester.tap(upload);
      await tester.pumpAndSettle();
      await screenMatchesGolden(tester, 'nubox_revision.${device.name}');
    });
  }
}

class _ExecSession extends Session {
  @override
  FutureOr<AuthSession> build() => const AuthSession(
    token: 't',
    branchId: '1',
    enabledApps: ['customers', 'sales'],
    branches: [BranchAssignment(branchId: 1, roleCode: 'KILDE_SALES_REP')],
  );
}
