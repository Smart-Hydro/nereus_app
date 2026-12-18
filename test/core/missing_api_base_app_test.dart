import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nereus_app/core/config/missing_api_base_app.dart';

void main() {
  testWidgets('explica qué falta y cómo compilar', (tester) async {
    await tester.pumpWidget(const MissingApiBaseApp());
    expect(find.byKey(const Key('missing-api-base-title')), findsOneWidget);
    expect(find.textContaining('NEREUS_API_BASE'), findsOneWidget);
  });
}
