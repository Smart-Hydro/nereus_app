import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/cache/read_cache.dart';
import 'package:nereus_app/core/providers.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/crm/data/fixture_crm_repository.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/presentation/kilde_access_requests.dart';
import 'package:nereus_app/features/crm/providers/crm_providers.dart';

class _Repo extends FixtureCrmRepository {
  final pending = <KildeAccessRequest>[
    const KildeAccessRequest(
      id: 7,
      email: 'nueva@smarthydro.cl',
      fullName: 'Nueva Persona',
    ),
  ];
  final approved = <String>[];
  final rejected = <int>[];

  @override
  Future<List<KildeAccessRequest>> kildeAccessRequests() async => [...pending];

  @override
  Future<void> approveAccessRequest(int id, String roleCode) async {
    approved.add('$id:$roleCode');
    pending.removeWhere((r) => r.id == id);
  }

  @override
  Future<void> rejectAccessRequest(int id) async {
    rejected.add(id);
    pending.removeWhere((r) => r.id == id);
  }
}

Future<void> _pump(WidgetTester tester, _Repo repo) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        readCacheProvider.overrideWithValue(ReadCache.memory()),
        crmRepositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(body: KildeAccessRequestsSection()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('la solicitud lee la respuesta de la API', () {
    final row = KildeAccessRequest.fromJson(const {
      'id': 3,
      'email': 'ana@smarthydro.cl',
      'full_name': '',
      'status': 'pending',
      'created': '2026-12-20T10:00:00Z',
    });
    expect(row.id, 3);
    expect(row.label, 'ana@smarthydro.cl');
    expect(row.created, isNotNull);
  });

  testWidgets('aprobar pide el rol y saca la solicitud de la lista', (
    tester,
  ) async {
    final repo = _Repo();
    await _pump(tester, repo);
    expect(find.text('Solicitudes de acceso (1)'), findsOneWidget);
    expect(find.text('Nueva Persona'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Aprobar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Líder'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Aprobar').last);
    await tester.pumpAndSettle();

    expect(repo.approved, ['7:KILDE_SALES_LEAD']);
    expect(find.text('Solicitudes de acceso (1)'), findsNothing);
  });

  testWidgets('rechazar pide confirmación', (tester) async {
    final repo = _Repo();
    await _pump(tester, repo);
    await tester.tap(find.text('Rechazar'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Rechazar'));
    await tester.pumpAndSettle();
    expect(repo.rejected, [7]);
  });

  testWidgets('sin solicitudes muestra estado vacío', (tester) async {
    final repo = _Repo()..pending.clear();
    await _pump(tester, repo);
    expect(
      find.text('No hay solicitudes de acceso pendientes.'),
      findsOneWidget,
    );
  });
}
