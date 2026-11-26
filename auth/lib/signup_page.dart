import 'package:auth/login_page.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Colors
const Color darkBlue = Color(0xFF0D1F3C);
const Color amber = Color(0xFFFFAB00);
const Color fieldBackground = Color(0xFFF4F7FD);
const Color fieldBorder = Color(0xFFDDE5F2);

// StatefulWidget because the screen changes (show/hide password, checkbox, date...)
class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  // The key lets us validate ALL the form fields with one call
  final _formKey = GlobalKey<FormState>();

  // Controllers let us read what the user typed
  final _lastNameController = TextEditingController(); // Nom
  final _firstNameController = TextEditingController(); // Prénom
  final _birthDateController =
      TextEditingController(); // text shown in the date field
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  DateTime?
  _selectedBirthDate; // the date chosen in the date picker (null = nothing yet)
  bool _hidePassword = true; // true = password hidden
  bool _acceptTerms = false; // checkbox state
  bool _showTermsError = false; // show the red message under the checkbox?

  // Free the memory used by the controllers when the page is closed
  @override
  void dispose() {
    _lastNameController.dispose();
    _firstNameController.dispose();
    _birthDateController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  //------------------------------------------------------------
  Future<void> signUp() async {
    try {
      final response = await Supabase.instance.client.auth.signUp(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        data: {
          'nom': _firstNameController.text,
          'prenom': _lastNameController.text,
          'date_naissance': _birthDateController.text,
        },
      );

      if (!mounted) return;

      if (response.session != null) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            //change LoginPage to HomePage
            builder: (context) => const LoginPage(),
          ),
        );
      }

    } on AuthException catch (error) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Something went wrong: $error')));
    }
  }
  //When user click in create account we need send him a code in mail for verification
  //------------------------------------------------------------

  // Opens the calendar and saves the chosen date
  Future<void> _pickBirthDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedBirthDate ?? DateTime(2000, 1, 1),
      firstDate: DateTime(1920),
      lastDate: DateTime.now(), // a birth date cannot be in the future
    );

    // pickedDate is null if the user cancelled
    if (pickedDate != null) {
      setState(() {
        _selectedBirthDate = pickedDate;
        // Format as dd/mm/yyyy (padLeft adds a 0: 5 -> 05)
        final day = pickedDate.day.toString().padLeft(2, '0');
        final month = pickedDate.month.toString().padLeft(2, '0');
        _birthDateController.text = '$day/$month/${pickedDate.year}';
      });
    }
  }

  // Called when the user taps "Créer un compte"
  Future<void> _submitForm() async {
    // validate() runs every validator below and returns true if all are OK
    final formIsValid = _formKey.currentState!.validate();

    // The checkbox is not a text field, so we check it ourselves
    setState(() {
      _showTermsError = !_acceptTerms;
    });

    if (formIsValid && _acceptTerms) {
      // TODO: later, send the data to your backend here
      await signUp();
    }
  }

  void _showTerms() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true, // allows a sheet taller than half the screen
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SizedBox(
          height:
              MediaQuery.of(sheetContext).size.height *
              0.6, // 60% of the screen
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Conditions d'utilisation",
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: darkBlue,
                  ),
                ),
                const SizedBox(height: 12),
                // Expanded + scroll: long text can be scrolled
                const Expanded(
                  child: SingleChildScrollView(
                    child: Text(
                      '1. Utilisation de l\'application\n'
                      'RoadAlert sert à signaler des pannes et incidents routiers. '
                      'Les signalements doivent être exacts et honnêtes.\n\n'
                      '2. Données personnelles\n'
                      'Vos informations (nom, e-mail, date de naissance) sont utilisées '
                      'uniquement pour le fonctionnement de votre compte.\n\n'
                      '3. Responsabilité\n'
                      'Vous êtes responsable des informations que vous publiez.\n\n',
                      style: TextStyle(fontSize: 15, height: 1.4),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () {
                      // Tick the checkbox and close the sheet
                      setState(() {
                        _acceptTerms = true;
                        _showTermsError = false;
                      });
                      Navigator.pop(sheetContext);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: amber,
                      foregroundColor: darkBlue,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      "J'accepte",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Small helper: the grey-blue rounded style shared by all fields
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

  // Small helper: the label text above each field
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
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Column(
                children: [
                  Image(
                    image: AssetImage('assets/images/logo.png'),
                    height: 110, // change this number to resize
                  ),
                  SizedBox(height: 6),
                  // Text.rich lets us use two colors in one title
                  Text.rich(
                    TextSpan(
                      style: TextStyle(
                        fontSize: 34,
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
                  SizedBox(height: 4),
                  Text(
                    'Créez votre compte gratuitement.',
                    style: TextStyle(color: Colors.white, fontSize: 15),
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
                        // ----- Nom (last name) -----
                        _label('Nom'),
                        TextFormField(
                          controller: _lastNameController,
                          textCapitalization: TextCapitalization.words,
                          decoration: _fieldStyle(
                            hint: 'Votre nom',
                            icon: Icons.person_outline,
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Le nom est obligatoire';
                            }
                            return null; // null = no error
                          },
                        ),

                        // ----- Prénom (first name) -----
                        _label('Prénom'),
                        TextFormField(
                          controller: _firstNameController,
                          textCapitalization: TextCapitalization.words,
                          decoration: _fieldStyle(
                            hint: 'Votre prénom',
                            icon: Icons.person_outline,
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Le prénom est obligatoire';
                            }
                            return null;
                          },
                        ),

                        // ----- Date de naissance (date picker) -----
                        _label('Date de naissance'),
                        TextFormField(
                          controller: _birthDateController,
                          readOnly: true, // the user can't type, only pick
                          onTap: _pickBirthDate, // open the calendar on tap
                          decoration: _fieldStyle(
                            hint: 'JJ/MM/AAAA',
                            icon: Icons.calendar_today_outlined,
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'La date de naissance est obligatoire';
                            }
                            return null;
                          },
                        ),

                        // ----- Adresse e-mail -----
                        _label('Adresse e-mail'),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: _fieldStyle(
                            hint: 'vous@exemple.com',
                            icon: Icons.mail_outline,
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return "L'adresse e-mail est obligatoire";
                            }
                            // Simple email pattern: text@text.text
                            final emailPattern = RegExp(
                              r'^[\w\.\-]+@[\w\-]+(\.[\w\-]+)+$',
                            );
                            if (!emailPattern.hasMatch(value.trim())) {
                              return "Format d'e-mail invalide";
                            }
                            return null;
                          },
                        ),

                        // ----- Mot de passe -----
                        _label('Mot de passe'),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _hidePassword, // true = show dots
                          decoration: _fieldStyle(
                            hint: '8 caractères minimum',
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
                            if (value.length < 8) {
                              return 'Minimum 8 caractères';
                            }
                            return null;
                          },
                        ),

                        const SizedBox(height: 16),

                        // ----- Checkbox: terms of use -----
                        Row(
                          children: [
                            Checkbox(
                              value: _acceptTerms,
                              activeColor: darkBlue,
                              onChanged: (newValue) {
                                setState(() {
                                  _acceptTerms = newValue ?? false;
                                  // Hide the error as soon as it's checked
                                  if (_acceptTerms) _showTermsError = false;
                                });
                              },
                            ),
                            Expanded(
                              // GestureDetector makes any widget tappable
                              child: GestureDetector(
                                onTap: _showTerms,
                                child: const Text(
                                  "J'accepte les conditions d'utilisation",
                                  style: TextStyle(
                                    color: Color(0xFF1E88E5),
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        // Red error message under the checkbox
                        if (_showTermsError)
                          const Padding(
                            padding: EdgeInsets.only(left: 12),
                            child: Text(
                              "Vous devez accepter les conditions d'utilisation",
                              style: TextStyle(color: Colors.red, fontSize: 12),
                            ),
                          ),

                        const SizedBox(height: 20),

                        // ----- Button: Créer un compte -----
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: ElevatedButton(
                            onPressed: _submitForm ,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: amber,
                              foregroundColor: darkBlue,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: const Text(
                              'Créer un compte',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // ----- Navigation: Déjà un compte ? Se connecter -----
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text('Déjà un compte ?'),
                            TextButton(
                              onPressed: () {
                                // Open the login page (the back button returns here)
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => const LoginPage(),
                                  ),
                                );
                              },
                              child: const Text(
                                'Se connecter',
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
