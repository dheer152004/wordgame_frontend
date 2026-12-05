import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nroq/screens/auth/register_screen.dart';

void main() {
  testWidgets('registration rejects uppercase usernames', (tester) async {
    final usernameController = TextEditingController();
    final emailController = TextEditingController();
    final displayNameController = TextEditingController();
    final passwordController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    addTearDown(usernameController.dispose);
    addTearDown(emailController.dispose);
    addTearDown(displayNameController.dispose);
    addTearDown(passwordController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: RegisterScreen(
              formKey: formKey,
              usernameController: usernameController,
              emailController: emailController,
              displayNameController: displayNameController,
              passwordController: passwordController,
            ),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField).at(0), 'User123');
    await tester.pump();

    expect(
      find.text('Username can only contain lowercase letters and numbers.'),
      findsOneWidget,
    );
  });

  testWidgets('registration rejects spaces in usernames and passwords', (
    tester,
  ) async {
    final usernameController = TextEditingController();
    final passwordController = TextEditingController();
    final emailController = TextEditingController();
    final displayNameController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    addTearDown(usernameController.dispose);
    addTearDown(passwordController.dispose);
    addTearDown(emailController.dispose);
    addTearDown(displayNameController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: RegisterScreen(
              formKey: formKey,
              usernameController: usernameController,
              emailController: emailController,
              displayNameController: displayNameController,
              passwordController: passwordController,
            ),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField).at(0), 'user name');
    await tester.enterText(find.byType(TextFormField).at(3), 'pass word');
    await tester.pump();

    expect(
      find.text('Username can only contain lowercase letters and numbers.'),
      findsOneWidget,
    );
    expect(find.text('Password cannot contain spaces.'), findsOneWidget);
  });
}
