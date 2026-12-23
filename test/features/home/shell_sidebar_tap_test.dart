import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/theme/app_theme.dart';
import 'package:nereus_app/features/home/presentation/home_shell.dart';
import 'package:nereus_app/features/home/presentation/shell_sidebar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/ui_prefs_fakes.dart';

void main() {
  testWidgets('cada ítem Kilde del menú lateral abre su ruta', (tester) async {
    tester.view.physicalSize = const Size(1400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    String? opened;
    await tester.pumpWidget(
      scoped(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Row(
              children: [
                ShellDesktopSidebar(
                  selected: 0,
                  onSelect: (index) => opened = shellDestinations[index].path,
                  session: null,
                  onLogout: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final section in ['VENTA', 'POSTVENTA', 'CONFIGURACIÓN']) {
      await tester.tap(find.text(section));
      await tester.pumpAndSettle();
    }

    const expected = {
      'Prospectos': '/prospectos',
      'Levantamientos': '/levantamientos',
      'Cotizaciones': '/kilde/cotizaciones',
      'Cliente': '/clients',
      'Pipeline': '/pipeline',
      'Consulta': '/kilde/consultas',
      'Fichas': '/fichas',
    };
    for (final entry in expected.entries) {
      await tester.tap(find.text(entry.key));
      await tester.pumpAndSettle();
      expect(opened, entry.value, reason: entry.key);
    }
  });
}
