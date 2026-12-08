import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:medtime_plus/main.dart';

void main() {
  testWidgets('MedTime Plus foundation renders the navigation shell', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AppShell(enableHomeData: false)));

    expect(find.text('Medicines'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Statistics'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
  });
}
