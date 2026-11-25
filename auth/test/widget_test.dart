import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:auth/signup_page.dart'; 

void main() {
  testWidgets('Empty form shows validation errors', (WidgetTester tester) async {
    // MaterialApp is required, because TextFormField and Scaffold need it
    await tester.pumpWidget(const MaterialApp(home: SignUpPage()));

    // Scroll to the button, then tap it without filling anything
    await tester.ensureVisible(find.text('Créer un compte'));
    await tester.tap(find.text('Créer un compte'));
    await tester.pump();

    // The error messages should now be on screen
    expect(find.text('Le nom est obligatoire'), findsOneWidget);
    expect(find.text('Le prénom est obligatoire'), findsOneWidget);
  });
}