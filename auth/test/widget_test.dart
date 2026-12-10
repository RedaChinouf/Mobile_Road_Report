import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:auth/forgot_password.dart';
import 'package:auth/login_page.dart';
import 'package:auth/my_reclamations_page.dart';
import 'package:auth/signup_page.dart';

void main() {
  testWidgets('Empty form shows validation errors', (
    WidgetTester tester,
  ) async {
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

  testWidgets('Forgot password form validates the email', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ForgotPasswordPage()));

    await tester.tap(find.text('Envoyer le lien'));
    await tester.pump();

    expect(find.text('Entrez une adresse e-mail valide'), findsOneWidget);
  });

  testWidgets('Login opens the forgot password page', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LoginPage()));

    await tester.tap(find.text('Mot de passe oublié ?'));
    await tester.pumpAndSettle();

    expect(find.text('Mot de passe oublié'), findsOneWidget);
  });

  testWidgets('Employee reclamations filter by danger level', (
    WidgetTester tester,
  ) async {
    final reclamations = [
      {
        'categorie': 'autre',
        'statut': 'inprogress',
        'danger_level': 'bas',
        'route_name': 'Rue basse',
      },
      {
        'categorie': 'autre',
        'statut': 'inprogress',
        'danger_level': 'haut',
        'route_name': 'Rue élevée',
      },
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MyReclamationsPage(
            isEmploye: true,
            isLoading: false,
            reclamations: reclamations,
            onRefresh: () async {},
            onSelectReclamation: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('Danger faible'), findsOneWidget);
    expect(find.text('Danger moyen'), findsOneWidget);
    expect(find.text('Danger élevé'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'En cours'), findsNothing);

    await tester.tap(find.text('Danger élevé'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Rue élevée'), findsOneWidget);
    expect(find.textContaining('Rue basse'), findsNothing);
  });

  testWidgets('Citizen reclamations keep status filters', (
    WidgetTester tester,
  ) async {
    final reclamations = [
      {
        'categorie': 'autre',
        'statut': 'inprogress',
        'danger_level': 'haut',
        'route_name': 'Rue en cours',
      },
      {
        'categorie': 'autre',
        'statut': 'resolu',
        'danger_level': 'bas',
        'route_name': 'Rue résolue',
      },
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MyReclamationsPage(
            isEmploye: false,
            isLoading: false,
            reclamations: reclamations,
            onRefresh: () async {},
            onSelectReclamation: (_) {},
          ),
        ),
      ),
    );

    expect(find.widgetWithText(ChoiceChip, 'En cours'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Résolus'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Refusés'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Danger élevé'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Résolus'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Rue résolue'), findsOneWidget);
    expect(find.textContaining('Rue en cours'), findsNothing);
  });
}
