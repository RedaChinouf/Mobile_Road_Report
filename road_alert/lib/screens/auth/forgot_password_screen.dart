import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/utils/helpers.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_scaffold.dart';
import '../../widgets/buttons.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    final res = await context.read<AuthProvider>().sendPasswordReset(_email.text);
    if (!mounted) return;
    setState(() => _loading = false);
    showSnack(context, res.message ?? 'Erreur.', error: !res.success);
    if (res.success) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      subtitle: 'Réinitialisez votre mot de passe',
      showBack: true,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Mot de passe oublié ?',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            const Text('Saisissez votre e-mail : nous vous enverrons un lien pour choisir un nouveau mot de passe.'),
            const SizedBox(height: 20),
            AppTextField(
              label: 'Email',
              hint: 'vous@exemple.com',
              icon: Icons.mail_outline,
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              validator: Validators.email,
            ),
            const SizedBox(height: 22),
            PrimaryButton(label: 'Envoyer le lien', loading: _loading, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
