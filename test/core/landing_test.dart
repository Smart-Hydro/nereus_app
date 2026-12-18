import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/routing/app_router.dart';

void main() {
  test('los roles Kilde aterrizan en el Pipeline y el resto en Inicio', () {
    expect(landingFor('KILDE_SALES_REP'), '/pipeline');
    expect(landingFor('KILDE_SALES_LEAD'), '/pipeline');
    expect(landingFor('OWNER'), '/home');
    expect(landingFor(null), '/home');
  });
}
