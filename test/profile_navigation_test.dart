import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nroq/screens/profile/profile_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('profile back button returns to the home screen', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ProfileScreen(),
                    ),
                  );
                },
                child: const Text('Open profile'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open profile'));
    await tester.pumpAndSettle();
    expect(find.text('Profile'), findsOneWidget);

    await tester.tap(find.byTooltip('Back to home'));
    await tester.pumpAndSettle();

    expect(find.text('Open profile'), findsOneWidget);
  });

  testWidgets('globe development feature opens from profile', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final navigatorKey = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      MaterialApp(navigatorKey: navigatorKey, home: const ProfileScreen()),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Globe'));
    final globeTapTarget = find.ancestor(
      of: find.text('Globe'),
      matching: find.byType(InkWell),
    );
    final gesture = await tester.startGesture(tester.getCenter(globeTapTarget));
    await gesture.up();

    expect(navigatorKey.currentState!.canPop(), isTrue);
  });

  testWidgets('canceling local data deletion preserves saved preferences', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'word_activity_history': 'saved history',
    });

    await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Delete local data'));
    await tester.tap(find.text('Delete local data'));
    await tester.pumpAndSettle();
    expect(find.text('Delete local data?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('word_activity_history'), 'saved history');
  });

  testWidgets('deleting local data preserves sign-in information', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'word_login_username': 'tester',
      'word_categories_cache': 'saved cache',
    });

    await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Delete local data'));
    await tester.tap(find.text('Delete local data'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('word_login_username'), 'tester');
    expect(preferences.getString('word_categories_cache'), isNull);
  });
}
