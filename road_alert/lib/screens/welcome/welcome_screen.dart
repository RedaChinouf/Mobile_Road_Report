import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/brand.dart';

/// Minimal home page: just "Bienvenue, <name>".
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<AuthProvider>().profile;
    final name = (profile?.fullName.trim().isNotEmpty ?? false)
        ? profile!.fullName.trim()
        : (profile?.email ?? '');

    return Scaffold(
      backgroundColor: AppColors.navy,
      body: SafeArea(
        child: SizedBox(
          width: double.infinity,
          child: Column(
            children: [
              const Spacer(flex: 3),
              Image.asset('assets/images/logo.png', height: 110),
              const SizedBox(height: 8),
              const BrandWordmark(fontSize: 36),
              const SizedBox(height: 32),
              Text('Bienvenue,',
                  style: GoogleFonts.poppins(color: Colors.white70, fontSize: 18)),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  name,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                      color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700),
                ),
              ),
              const Spacer(flex: 4),
              TextButton.icon(
                onPressed: () => context.read<AuthProvider>().signOut(),
                icon: const Icon(Icons.logout, color: Colors.white70),
                label: const Text('Se déconnecter',
                    style: TextStyle(color: Colors.white70)),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
