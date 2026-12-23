import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/data/fixture_crm_repository.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/crm/domain/kilde_edit_grant.dart';
import 'package:nereus_app/features/crm/domain/kilde_rules.dart';
import 'package:nereus_app/features/crm/presentation/case_ownership.dart';

void main() {
  caseWithoutEditIsForeignTest();
  group('reglas', () {
    test('sin dato del API se asume editable', () {
      expect(caseEditable(null), isTrue);
      expect(caseEditable(false), isFalse);
    });

    test('caso ajeno por id y, sin ids, por nombre', () {
      expect(isForeignCase(ownerId: '5', myUserId: 5), isFalse);
      expect(isForeignCase(ownerId: '6', myUserId: 5), isTrue);
      expect(
        isForeignCase(ownerLabel: 'Ana Pérez', myName: 'ana pérez'),
        isFalse,
      );
      expect(isForeignCase(ownerLabel: 'Ana Pérez', myName: 'Luis'), isTrue);
      expect(isForeignCase(), isFalse);
    });

    test('texto del aviso', () {
      expect(foreignCaseLabel('Ana', canEdit: true), 'Caso de Ana');
      expect(
        foreignCaseLabel('Ana', canEdit: false),
        'Caso de Ana · solo lectura',
      );
      expect(foreignCaseLabel(null, canEdit: true), 'Caso de otra persona');
    });

    test('solo Líder, OWNER y ADMIN_LOCAL gestionan permisos', () {
      expect(canManageEditGrants(kildeSalesLead), isTrue);
      expect(canManageEditGrants('OWNER'), isTrue);
      expect(canManageEditGrants('ADMIN_LOCAL'), isTrue);
      expect(canManageEditGrants(kildeSalesRep), isFalse);
      expect(canManageEditGrants(null), isFalse);
    });

    test('Derivar caso solo en etapas que lo permiten', () {
      expect(
        showDeriveCase(
          canEdit: true,
          stageAllowsDerivation: true,
          stageIsClosed: false,
        ),
        isTrue,
      );
      expect(
        showDeriveCase(
          canEdit: true,
          stageAllowsDerivation: false,
          stageIsClosed: false,
        ),
        isFalse,
      );
      expect(
        showDeriveCase(
          canEdit: false,
          stageAllowsDerivation: true,
          stageIsClosed: false,
        ),
        isFalse,
      );
      expect(
        showDeriveCase(
          canEdit: true,
          stageAllowsDerivation: true,
          stageIsClosed: true,
        ),
        isFalse,
      );
    });

    test('acciones abiertas excluyen las terminadas', () {
      final open = openCaseActions(const [
        FollowUpItem(id: '1', description: 'Llamar'),
        FollowUpItem(id: '2', description: 'Enviar', isCompleted: true),
      ]);
      expect(open.map((i) => i.id), ['1']);
    });
  });

  group('modelos', () {
    test('oportunidad lee can_edit, owner_label y responsable', () {
      final deal = OpportunityItem.fromJson(const {
        'id': '1',
        'title': 'Planta',
        'can_edit': false,
        'owner_label': 'Ana',
        'assigned_to': 9,
      });
      expect(deal.canEdit, isFalse);
      expect(deal.ownerLabel, 'Ana');
      expect(deal.assignedToId, '9');
      expect(OpportunityItem.fromJson(const {'id': '2'}).canEdit, isTrue);
    });

    test('prospecto y etapa leen los campos nuevos', () {
      final lead = LeadItem.fromJson(const {
        'id': '1',
        'first_name': 'Luis',
        'can_edit': false,
        'owner_label': 'Ana',
      });
      expect(lead.canEdit, isFalse);
      expect(lead.ownerLabel, 'Ana');
      final stage = OpportunityStageItem.fromJson(const {
        'id': '3',
        'name': 'Cotización',
        'allows_derivation': true,
      });
      expect(stage.allowsDerivation, isTrue);
    });

    test('presentStages conserva allows_derivation', () {
      final stages = presentStages(const [
        OpportunityStageItem(
          id: '1',
          name: 'Cotización',
          order: 1,
          allowsDerivation: true,
        ),
        OpportunityStageItem(id: '2', name: 'Prospección', order: 2),
      ]);
      expect(stages.firstWhere((s) => s.id == '1').allowsDerivation, isTrue);
      expect(stages.firstWhere((s) => s.id == '2').allowsDerivation, isFalse);
    });

    test('permiso por caso', () {
      final grant = KildeEditGrant.fromJson(const {
        'id': 'g1',
        'grantee_id': 4,
        'grantee_label': 'Luis',
        'scope': 'CASE',
        'opportunity_id': 'o1',
        'from_stage_id': 's2',
        'is_active': true,
      });
      expect(grant.scope, EditGrantScope.caseScope);
      expect(grant.opportunityId, 'o1');
      expect(
        editGrantSummary(scope: grant.scope.code, stageName: 'Cotización'),
        'Toma el caso desde Cotización hasta el cierre',
      );
      expect(
        editGrantSummary(scope: 'USER', targetLabel: 'Ana'),
        'Puede editar los casos de Ana',
      );
    });
  });

  test('repositorio fixture: otorgar, derivar y revocar', () async {
    final repo = FixtureCrmRepository();
    await repo.createEditGrant(granteeId: '4', scope: EditGrantScope.all);
    await repo.createEditGrant(
      granteeId: '4',
      scope: EditGrantScope.user,
      targetUserId: '5',
    );
    final deal = (await repo.opportunities()).first;
    await repo.deriveCase(deal.id, granteeId: '4', reassign: true);
    var grants = await repo.editGrants();
    expect(grants.map((g) => g.scope), [
      EditGrantScope.all,
      EditGrantScope.user,
      EditGrantScope.caseScope,
    ]);
    await repo.revokeEditGrant(grants.first.id);
    grants = await repo.editGrants();
    expect(grants.length, 2);
  });

  testWidgets('aviso de caso ajeno muestra responsable y próxima acción', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CaseOwnerBanner(
            ownerLabel: 'Ana',
            canEdit: false,
            nextAction: 'Llamada · 12/01',
          ),
        ),
      ),
    );
    expect(find.text('Caso de Ana · solo lectura'), findsOneWidget);
    expect(find.text('Próxima acción: Llamada · 12/01'), findsOneWidget);
  });

  testWidgets('antes de crear en caso ajeno lista las acciones abiertas', (
    tester,
  ) async {
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await confirmForeignAction(
              context,
              ownerLabel: 'Ana',
              items: const [
                FollowUpItem(id: '1', description: 'Llamar al cliente'),
              ],
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Caso de Ana'), findsOneWidget);
    expect(find.text('Llamar al cliente'), findsOneWidget);
    await tester.tap(find.text('Crear de todos modos'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });
}

void caseWithoutEditIsForeignTest() {
  test('sin permiso de edicion el caso es ajeno aunque falte la sesion', () {
    expect(isForeignCase(canEdit: false), isTrue);
    expect(isForeignCase(), isFalse);
  });
}
