import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:nroq/screens/home/widget/home_bottom_nav.dart';

void main() {
  testWidgets('bottom navigation uses distinct cards and quiz icons', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(bottomNavigationBar: HomeBottomNav())),
    );

    expect(find.byIcon(Icons.home_rounded), findsOneWidget);
    expect(find.byIcon(LucideIcons.walletCards), findsOneWidget);
    expect(find.byIcon(LucideIcons.listChecks), findsOneWidget);
    expect(find.byIcon(Icons.person_outline_rounded), findsOneWidget);

    await tester.tap(find.byIcon(LucideIcons.listChecks));
    await tester.pumpAndSettle();

    expect(find.byIcon(LucideIcons.type), findsOneWidget);
    expect(find.byIcon(LucideIcons.fileImage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
