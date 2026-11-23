import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/routing/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/helpers.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_scaffold.dart';
import '../../widgets/buttons.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _accepted = false;
  bool _termsError = false;
  bool _loading = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final valid = _formKey.currentState!.validate();
    setState(() => _termsError = !_accepted);
    if (!valid || !_accepted) return;
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    final res = await context
        .read<AuthProvider>()
        .signUp(_name.text, _email.text, _password.text);
    if (!mounted) return;
    setState(() => _loading = false);
    if (!res.success) {
      showSnack(context, res.message ?? 'Inscription impossible.', error: true);
      return;
    }
    showSnack(context, res.message ?? 'Compte créé.');
    if (res.needsConfirmation) {
      Navigator.of(context).pop(); // back to login, waiting for e-mail confirmation
    } else {
      AppRouter.toRoot(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      subtitle: 'Créez votre compte',
      showBack: true,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTextField(
              label: 'Nom complet',
              hint: 'Jean Dupont',
              icon: Icons.person_outline,
              controller: _name,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              validator: Validators.fullName,
            ),
            const SizedBox(height: 14),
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
            const SizedBox(height: 14),
            AppTextField(
              label: 'Mot de passe',
              hint: '8 caractères minimum',
              icon: Icons.lock_outline,
              isPassword: true,
              controller: _password,
              textInputAction: TextInputAction.next,
              validator: Validators.newPassword,
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Confirmer le mot de passe',
              hint: '••••••••',
              icon: Icons.lock_outline,
              isPassword: true,
              controller: _confirm,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              validator: (v) => Validators.confirmPassword(v, _password.text),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  value: _accepted,
                  activeColor: AppColors.navy,
                  isError: _termsError,
                  onChanged: (v) => setState(() {
                    _accepted = v ?? false;
                    _termsError = false;
                  }),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text.rich(
                      TextSpan(
                        text: 'J\'accepte les ',
                        children: [
                          TextSpan(
                              text: 'conditions d\'utilisation',
                              style: const TextStyle(
                                  color: AppColors.blue, decoration: TextDecoration.underline)),
                          const TextSpan(text: ' et la '),
                          TextSpan(
                              text: 'politique de confidentialité',
                              style: const TextStyle(
                                  color: AppColors.blue, decoration: TextDecoration.underline)),
                          const TextSpan(text: '.'),
                        ],
                      ),
                      style: const TextStyle(fontSize: 13.5),
                    ),
                  ),
                ),
              ],
            ),
            if (_termsError)
              const Padding(
                padding: EdgeInsets.only(left: 12, bottom: 4),
                child: Text('Vous devez accepter les conditions.',
                    style: TextStyle(color: AppColors.danger, fontSize: 12.5)),
              ),
            const SizedBox(height: 12),
            PrimaryButton(label: 'Créer mon compte', loading: _loading, onPressed: _submit),
            const SizedBox(height: 16),
            Center(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('Déjà un compte ?'),
                  AuthLink(text: 'Se connecter', onTap: () => Navigator.of(context).pop()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
