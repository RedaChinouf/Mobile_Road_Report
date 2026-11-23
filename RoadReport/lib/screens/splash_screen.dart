import 'dart:async';

import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_styles.dart';
import '../utils/page_transitions.dart';
import '../widgets/app_logo.dart';
import 'login_screen.dart';

import '../services/auth_service.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 2500), _goNext);
  }

  Future<void> _goNext() async {
    final autoLogin = await AuthService.instance.shouldAutoLogin();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      fadeSlideRoute(autoLogin ? const HomeScreen() : const LoginScreen()),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Navy gradient is the fallback if splash_bg.png is missing.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.primary, Color(0xFF123F70)],
              ),
            ),
          ),
          Image.asset(
            AppConstants.splashBgPath,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
          SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 3),
                const AppLogo(size: 110, onDark: true, showCircle: false),
                const SizedBox(height: 12),
                const Text(
                  AppConstants.tagline,
                  style: TextStyle(color: Colors.white, fontSize: 14),
                ),
                const Spacer(flex: 4),
                const SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: AppColors.secondary,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Loading...',
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
