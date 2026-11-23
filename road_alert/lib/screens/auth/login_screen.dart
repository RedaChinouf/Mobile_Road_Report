import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show OAuthProvider;
import '../../core/routing/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/helpers.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_scaffold.dart';
import '../../widgets/buttons.dart';
import 'employee_login_screen.dart';
import 'forgot_password_screen.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _remember = true;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    context.read<AuthProvider>().rememberedEmail().then((e) {
      if (mounted && e != null && _email.text.isEmpty) _email.text = e;
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    final res = await context.read<AuthProvider>().signIn(
          _email.text,
          _password.text,
          remember: _remember,
          employeeOnly: false,
        );
    if (!mounted) return;
    setState(() => _loading = false);
    if (res.success) {
      showSnack(context, 'Connexion réussie. Bienvenue !');
      AppRouter.toRoot(context);
    } else {
      showSnack(context, res.message ?? 'Erreur de connexion.', error: true);
    }
  }

  Future<void> _oauth(OAuthProvider provider) async {
    final res = await context.read<AuthProvider>().signInWithProvider(provider);
    if (!mounted) return;
    if (!res.success) showSnack(context, res.message ?? 'Erreur.', error: true);
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      subtitle: 'Signalez une panne en 30 secondes.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTextField(
              label: 'Email',
              hint: 'vous@exemple.com',
              icon: Icons.mail_outline,
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              validator: Validators.email,
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Mot de passe',
              hint: '••••••••',
              icon: Icons.lock_outline,
              isPassword: true,
              controller: _password,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              autofillHints: const [AutofillHints.password],
              validator: Validators.loginPassword,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: AuthLink(
                text: 'Mot de passe oublié ?',
                onTap: () => AppRouter.push(context, const ForgotPasswordScreen()),
              ),
            ),
            Row(
              children: [
                Checkbox(
                  value: _remember,
                  activeColor: AppColors.navy,
                  onChanged: (v) => setState(() => _remember = v ?? false),
                ),
                const Text('Se souvenir de moi', style: TextStyle(fontSize: 14)),
              ],
            ),
            const SizedBox(height: 8),
            PrimaryButton(label: 'Se connecter', loading: _loading, onPressed: _submit),
            const SizedBox(height: 18),
            Row(children: const [
              Expanded(child: Divider()),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: Text('ou continuer avec',
                    style: TextStyle(color: AppColors.muted, fontSize: 13)),
              ),
              Expanded(child: Divider()),
            ]),
            const SizedBox(height: 16),
            SocialButton(
              label: 'Continuer avec Google',
              leading: SocialButton.google(),
              onPressed: () => _oauth(OAuthProvider.google),
            ),
            const SizedBox(height: 12),
            SocialButton(
              label: 'Continuer avec Apple',
              leading: SocialButton.apple(),
              onPressed: () => _oauth(OAuthProvider.apple),
            ),
            const SizedBox(height: 20),
            Center(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('Pas de compte ?'),
                  AuthLink(
                    text: 'Créer un compte',
                    onTap: () => AppRouter.push(context, const SignupScreen()),
                  ),
                ],
              ),
            ),
            Center(
              child: AuthLink(
                text: 'Espace Employé',
                icon: Icons.work_outline,
                onTap: () => AppRouter.push(context, const EmployeeLoginScreen()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
