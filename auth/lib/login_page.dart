// ---------------------------------------------------------------
// LoginPage: login screen (UI + basic validation only)
// ---------------------------------------------------------------

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'forgot_password.dart';
import 'signup_page.dart'; // reuse the colors (darkBlue, amber...) and open SignUpPage
import 'home_page.dart';

import 'package:shared_preferences/shared_preferences.dart'; //This Packege for remebre me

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
  bool _rememberMe = false; // checked by default, like your design

  // Free the memory used by the controllers when the page is closed
  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? emailError;
  String? passwordError;

  // Called when the user taps "Se connecter"
  Future<void> login() async {
    setState(() {
      emailError = null;
      passwordError = null;
    });

    // Check if email is empty
    if (_emailController.text.trim().isEmpty) {
      setState(() {
        emailError = 'Please enter your email';
      });
      return;
    }

    // Check if email format is correct
    if (!_emailController.text.contains('@') ||
        !_emailController.text.contains('.')) {
      setState(() {
        emailError = 'Please enter a valid email';
      });
      return;
    }

    // Check if password is empty
    if (_passwordController.text.isEmpty) {
      setState(() {
        passwordError = 'Please enter your password';
      });
      return;
    }

    // Connect to Supabase
    try {
      // Connect to Supabase and authenticate the user
      await Supabase.instance.client.auth.signInWithPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      //Get SharedPreferences
      final prefs = await SharedPreferences.getInstance();

      //Save the Remember me choice
      await prefs.setBool('rememberMe', _rememberMe);

      /* Check if the page is still active : 
      mounted == true: Your Login page still exists  
      mounted == false: Your Login page has been closed or removed.
      */
      if (!mounted) return;

      // Go to HomePage after successful login
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          //change it to Home page
          builder: (context) => const HomePage(),
        ),
      );
    } on AuthException {
      //showSnackBar when user not sign up
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Email or password is incorrect'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      //Error In server or somting else
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Connection problem. Please try again'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 3),
        ),
      );
    }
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
                        ),

                        if (emailError != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 5, left: 5),
                            child: Text(
                              emailError!,
                              style: const TextStyle(
                                color: Colors.red,
                                fontSize: 12,
                              ),
                            ),
                          ),

                        // ----- Mot de passe -----
                        _label('Mot de passe'),

                        TextFormField(
                          controller: _passwordController,
                          obscureText: _hidePassword,
                          decoration:
                              _fieldStyle(
                                hint: 'Votre mot de passe',
                                icon: Icons.lock_outline,
                              ).copyWith(
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _hidePassword
                                        ? Icons.visibility_off
                                        : Icons.visibility,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _hidePassword = !_hidePassword;
                                    });
                                  },
                                ),
                              ),
                        ),

                        if (passwordError != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 5, left: 5),
                            child: Text(
                              passwordError!,
                              style: const TextStyle(
                                color: Colors.red,
                                fontSize: 12,
                              ),
                            ),
                          ),

                        // Remember me checkbox
                        Row(
                          children: [
                            Checkbox(
                              value: _rememberMe,

                              // When the user clicks the checkbox
                              onChanged: (value) {
                                setState(() {
                                  _rememberMe = value!;
                                });
                              },
                            ),

                            const Text('Remember me'),
                          ],
                        ),

                        // ----- Mot de passe oublié ? -----
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const ForgotPasswordPage(),
                                ),
                              );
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

                        // ----- Button: Se connecter -----
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: ElevatedButton(
                            //Connect your Login button
                            onPressed: login,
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
