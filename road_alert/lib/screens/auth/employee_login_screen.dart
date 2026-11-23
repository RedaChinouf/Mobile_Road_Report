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

class EmployeeLoginScreen extends StatefulWidget {
  const EmployeeLoginScreen({super.key});

  @override
  State<EmployeeLoginScreen> createState() => _EmployeeLoginScreenState();
}

class _EmployeeLoginScreenState extends State<EmployeeLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _id = TextEditingController();
  final _password = TextEditingController();
  bool _remember = false;
  bool _loading = false;

  @override
  void dispose() {
    _id.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    final res = await context.read<AuthProvider>().signIn(
          _id.text,
          _password.text,
          remember: _remember,
          employeeOnly: true,
        );
    if (!mounted) return;
    setState(() => _loading = false);
    if (res.success) {
      showSnack(context, 'Accès agent autorisé.');
      AppRouter.toRoot(context);
    } else {
      showSnack(context, res.message ?? 'Erreur de connexion.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      subtitle: 'Accès réservé aux agents communaux.',
      showBack: true,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Espace Employé',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 18),
            AppTextField(
              label: 'Identifiant professionnel',
              hint: 'E-mail professionnel',
              icon: Icons.badge_outlined,
              controller: _id,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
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
              validator: Validators.loginPassword,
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
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: const [
                  Icon(Icons.verified_user, color: AppColors.navy, size: 34),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Accès sécurisé réservé aux agents communaux. Les comptes sont créés et autorisés par l\'administration.',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: AuthLink(
                text: 'Retour à l\'espace citoyen',
                onTap: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
