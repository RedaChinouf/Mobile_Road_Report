import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../utils/app_styles.dart';
import '../utils/page_transitions.dart';
import 'login_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.user;
    final name = user?.userMetadata?['full_name'] ?? user?.email ?? '';

    return Scaffold(
      appBar: AppBar(title: const Text(AppConstants.appName)),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Welcome, $name', style: AppStyles.h2),
            const SizedBox(height: 24),
            OutlinedButton(
              onPressed: () async {
                await AuthService.instance.signOut();
                if (!context.mounted) return;
                Navigator.of(context).pushAndRemoveUntil(
                  fadeSlideRoute(const LoginScreen()),
                  (_) => false,
                );
              },
              child: const Text('Sign out'),
            ),
          ],
        ),
      ),
    );
  }
}