import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/utils/helpers.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_scaffold.dart';
import '../../widgets/buttons.dart';

/// Shown after the user opens the reset link from the e-mail (deep link).
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final res = await context.read<AuthProvider>().setNewPassword(_password.text);
    if (!mounted) return;
    setState(() => _loading = false);
    showSnack(context, res.message ?? 'Erreur.', error: !res.success);
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      subtitle: 'Choisissez un nouveau mot de passe',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTextField(
              label: 'Nouveau mot de passe',
              icon: Icons.lock_outline,
              isPassword: true,
              controller: _password,
              textInputAction: TextInputAction.next,
              validator: Validators.newPassword,
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Confirmer le mot de passe',
              icon: Icons.lock_outline,
              isPassword: true,
              controller: _confirm,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              validator: (v) => Validators.confirmPassword(v, _password.text),
            ),
            const SizedBox(height: 22),
            PrimaryButton(label: 'Enregistrer', loading: _loading, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
