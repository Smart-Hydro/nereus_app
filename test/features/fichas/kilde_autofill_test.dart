import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/features/crm/domain/crm_models.dart';
import 'package:nereus_app/features/customers/domain/client_models.dart';
import 'package:nereus_app/features/fichas/domain/kilde_autofill.dart';

void main() {
  const client = ClientItem(
    id: 'c1',
    name: 'APR Valle del Itata',
    email: 'apr@itata.cl',
    phone: '+56911112222',
    region: 'Ñuble',
    commune: 'Quillón',
    sector: 'Riego',
  );
  const lead = LeadItem(
    id: 'l1',
    firstName: 'Marta',
    lastName: 'Soto',
    company: 'Comité APR',
    email: 'marta@apr.cl',
    phone: '+56933334444',
    status: 'QUALIFIED',
    region: 'Biobío',
    commune: 'Yumbel',
  );
  const deal = OpportunityItem(
    id: 'o1',
    title: 'Ampliación',
    assignedToName: 'Josefa Lagos',
    clientName: 'APR Valle del Itata',
    region: 'Ñuble',
  );

  test('el cliente manda sobre el prospecto y trae al responsable', () {
    final known = kildeAutofill(
      deal: deal,
      lead: lead,
      client: client,
      executive: 'Otra Persona',
    );
    expect(known['ejecutivo'], 'Josefa Lagos');
    expect(known['cliente_empresa'], 'APR Valle del Itata');
    expect(known['cliente_contacto'], 'Marta Soto');
    expect(known['cliente_correo'], 'marta@apr.cl');
    expect(known['cliente_region'], 'Ñuble');
    expect(known['cliente_comuna'], 'Quillón');
    expect(known['cliente_sector'], 'Riego');
  });

  test('un prospecto sin cliente usa sus propios datos', () {
    final known = kildeAutofill(lead: lead, executive: 'Yo');
    expect(known['ejecutivo'], 'Yo');
    expect(known['cliente_empresa'], 'Comité APR');
    expect(known['cliente_region'], 'Biobío');
    expect(known.containsKey('cliente_sector'), isFalse);
  });

  test('solo se rellena lo que está vacío', () {
    final result = fillBlankAnswers(
      {'cliente_empresa': 'Escrita a mano', 'cliente_contacto': '  '},
      {'cliente_empresa': 'Del CRM', 'cliente_contacto': 'Marta Soto'},
    );
    expect(result['cliente_empresa'], 'Escrita a mano');
    expect(result['cliente_contacto'], 'Marta Soto');
  });
}
