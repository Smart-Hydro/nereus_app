import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/config/app_config.dart';
import 'package:nereus_app/core/network/api_error.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/auth/domain/session_models.dart';
import 'package:nereus_app/features/auth/providers/session_controller.dart';
import 'package:nereus_app/features/crm/data/fixture_crm_repository.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/presentation/lead_source_field.dart';
import 'package:nereus_app/features/crm/presentation/lead_sources_tab.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

class _Session extends Session {
  _Session(this.role);
  final String role;

  @override
  FutureOr<AuthSession> build() => AuthSession(
    token: 't',
    branchId: '1',
    enabledApps: const ['customers'],
    branches: [BranchAssignment(branchId: 1, roleCode: role)],
  );
}

final _sources = <LeadSourceItem>[
  const LeadSourceItem(id: 'a', name: 'Feria', color: '#1890ff'),
  const LeadSourceItem(
    id: 'b',
    name: 'Antigua',
    color: '#DC2626',
    isActive: false,
  ),
  const LeadSourceItem(id: 'c', name: 'Web', color: '#638110'),
];

Widget _host({
  required String role,
  required Widget child,
  FixtureCrmRepository? repo,
}) {
  return ProviderScope(
    overrides: [
      appConfigProvider.overrideWithValue(
        const AppConfig(debug: true, dataMode: NereusDataMode.fixture),
      ),
      sessionProvider.overrideWith(() => _Session(role)),
      leadSourcesProvider.overrideWith((ref) async => _sources),
      if (repo != null) crmRepositoryProvider.overrideWithValue(repo),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: child),
    ),
  );
}

void _noop(String _) {}

void main() {
  group('repositorio de orígenes (fixture)', () {
    test('rechaza nombre duplicado con el mensaje del API', () async {
      final repo = FixtureCrmRepository();
      await repo.createLeadSource(name: 'Nueva');
      expect(
        () => repo.createLeadSource(name: 'nueva'),
        throwsA(
          isA<ApiError>().having(
            (e) => e.message,
            'mensaje',
            'Ya existe un registro con este nombre en esta sucursal.',
          ),
        ),
      );
    });

    test('desactivar no borra y el listado conserva inactivos', () async {
      final repo = FixtureCrmRepository();
      final target = (await repo.leadSources()).first;
      final updated = await repo.updateLeadSource(
        id: target.id,
        isActive: false,
      );
      expect(updated.isActive, isFalse);
      final after = await repo.leadSources();
      expect(after.map((s) => s.id), contains(target.id));
      expect(after.firstWhere((s) => s.id == target.id).isActive, isFalse);
    });
  });

  testWidgets(
    'el selector solo ofrece activos y el líder ve "+ Nuevo origen"',
    (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          role: 'KILDE_SALES_LEAD',
          child: const LeadSourceField(
            value: '',
            canCreate: true,
            onChanged: _noop,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      expect(find.text('Feria'), findsWidgets);
      expect(find.text('Web'), findsWidgets);
      expect(find.text('Antigua'), findsNothing);
      expect(find.text('+ Nuevo origen'), findsOneWidget);
    },
  );

  testWidgets('sin permiso de líder no aparece "+ Nuevo origen"', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        role: 'SALES_REP',
        child: const LeadSourceField(
          value: '',
          canCreate: false,
          onChanged: _noop,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    expect(find.text('+ Nuevo origen'), findsNothing);
  });

  testWidgets(
    'la pestaña Orígenes muestra inactivos y el editor muestra el duplicado',
    (tester) async {
      final repo = FixtureCrmRepository();
      await tester.pumpWidget(
        _host(
          role: 'KILDE_SALES_LEAD',
          repo: repo,
          child: const LeadSourcesTab(canManage: true),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Inactivo'), findsOneWidget);
      expect(find.text('Activo'), findsWidgets);

      await tester.tap(find.text('Nuevo origen'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Referido APR');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(
        find.text('Ya existe un registro con este nombre en esta sucursal.'),
        findsOneWidget,
      );
    },
  );
}
