import 'package:flutter/material.dart';
import 'home_page.dart';

import 'signup_page.dart'; // reuse the colors (darkBlue, amber...) and open SignUpPage

// ---------------------------------------------------------------
// LoginPage: login screen (UI + basic validation only)
// File location in your project: lib/login_page.dart
// ---------------------------------------------------------------

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  // ===== Everything below goes INSIDE _LoginPageState =====

  // The key lets us validate all the form fields with one call
  final _formKey = GlobalKey<FormState>();

  // Controllers let us read what the user typed
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _hidePassword = true; // true = password hidden
  bool _rememberMe =
      true; // "Se souvenir de moi" (checked by default, like your design)

  // Free the memory used by the controllers when the page is closed
  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // Called when the user taps "Se connecter"
  void _login() {
    // validate() runs every validator below and returns true if all are OK
    if (_formKey.currentState!.validate()) {
      // TODO: later, send email + password to your backend here
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Connexion valide ✅')));
    Navigator.pushReplacement(
  context,
  MaterialPageRoute(
    builder: (context) => const HomePage(),
  ),
);}
  }

  // Helper: the rounded style shared by both fields
  InputDecoration _fieldStyle({
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: darkBlue),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: fieldBackground,
      contentPadding: const EdgeInsets.symmetric(vertical: 18),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: fieldBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: fieldBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: darkBlue, width: 1.5),
      ),
    );
  }

  // Helper: the label text above each field
  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: darkBlue,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: darkBlue, // dark header background
      body: SafeArea(
        child: Column(
          children: [
            // ---------- Dark header ----------
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Column(
                children: [
                  // Replace this icon with Image.asset('assets/logo.png') if you have a logo
                  // ../assets/images/logo.png (is'nt work in flutter)
                  Image(
                    image: AssetImage('assets/images/logo.png'),
                    height: 110, // change this number to resize
                  ),
                  SizedBox(height: 6),
                  // Text.rich lets us use two colors in one title
                  Text.rich(
                    TextSpan(
                      style: TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.bold,
                      ),
                      children: [
                        TextSpan(
                          text: 'Road',
                          style: TextStyle(color: Colors.white),
                        ),
                        TextSpan(
                          text: 'Alert',
                          style: TextStyle(color: amber),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Signalez une panne en 30 secondes.',
                    style: TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ],
              ),
            ),

            // ---------- White form area ----------
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(40),
                    topRight: Radius.circular(40),
                  ),
                ),
                // Scrollable so the keyboard doesn't hide the fields
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ----- Email -----
                        _label('Email'),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: _fieldStyle(
                            hint: 'vous@exemple.com',
                            icon: Icons.mail_outline,
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return "L'email est obligatoire";
                            }
                            // Simple email pattern: text@text.text
                            final emailPattern = RegExp(
                              r'^[\w\.\-]+@[\w\-]+(\.[\w\-]+)+$',
                            );
                            if (!emailPattern.hasMatch(value.trim())) {
                              return "Format d'e-mail invalide";
                            }
                            return null; // null = no error
                          },
                        ),

                        // ----- Mot de passe -----
                        _label('Mot de passe'),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _hidePassword, // true = show dots
                          decoration: _fieldStyle(
                            hint: '••••••••',
                            icon: Icons.lock_outline,
                            // Eye icon: toggles show/hide
                            suffixIcon: IconButton(
                              icon: Icon(
                                _hidePassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: darkBlue,
                              ),
                              onPressed: () {
                                setState(() {
                                  _hidePassword = !_hidePassword;
                                });
                              },
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Le mot de passe est obligatoire';
                            }
                            return null;
                          },
                        ),

                        // ----- Mot de passe oublié ? -----
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () {
                              // TODO: open the "forgot password" page
                            },
                            child: const Text(
                              'Mot de passe oublié ?',
                              style: TextStyle(
                                color: Color(0xFF1E88E5),
                                fontWeight: FontWeight.bold,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ),

                        // ----- Se souvenir de moi -----
                        Row(
                          children: [
                            Checkbox(
                              value: _rememberMe,
                              activeColor: darkBlue,
                              onChanged: (newValue) {
                                setState(() {
                                  _rememberMe = newValue ?? false;
                                });
                              },
                            ),
                            const Text('Se souvenir de moi'),
                          ],
                        ),

                        const SizedBox(height: 16),

                        // ----- Button: Se connecter -----
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: ElevatedButton(
                            onPressed: _login,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: amber,
                              foregroundColor: darkBlue,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Se connecter',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                SizedBox(width: 8),
                                Icon(Icons.chevron_right),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // ----- Navigation: Pas de compte ? Créer un compte -----
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text('Pas encore de compte ?'),
                            TextButton(
                              onPressed: () {
                                // Open the sign up page (the back button returns here)
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => const SignUpPage(),
                                  ),
                                );
                              },
                              child: const Text(
                                'Créer un compte',
                                style: TextStyle(
                                  color: Color(0xFF1E88E5),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
