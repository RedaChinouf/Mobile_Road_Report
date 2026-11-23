import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_theme.dart';
import 'brand.dart';

/// Navy header (logo + brand + subtitle) over a white rounded card, as in the mockup.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.subtitle,
    required this.child,
    this.showBack = false,
  });

  final String subtitle;
  final Widget child;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: Colors.white,
      body: LayoutBuilder(builder: (context, constraints) {
        final cardMinHeight = math.max(0.0, constraints.maxHeight - 250 - topPadding);
        return SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF0A1D3A), Color(0xFF0E2A55)],
              ),
            ),
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(24, topPadding + 16, 24, 22),
                        child: SizedBox(
                          width: double.infinity,
                          child: Column(
                          children: [
                            Image.asset('assets/images/logo.png', height: 92),
                            const SizedBox(height: 2),
                            const BrandWordmark(fontSize: 36),
                            const SizedBox(height: 4),
                            Text(
                              subtitle,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                  color: Colors.white,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                        ),
                      ),
                      if (showBack)
                        Positioned(
                          left: 4,
                          top: topPadding + 4,
                          child: IconButton(
                            icon: const Icon(Icons.arrow_back, color: Colors.white),
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  width: double.infinity,
                  constraints: BoxConstraints(minHeight: cardMinHeight),
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                  ),
                  child: child,
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}

class AuthLink extends StatelessWidget {
  const AuthLink({super.key, required this.text, required this.onTap, this.icon});
  final String text;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: AppColors.navy),
              const SizedBox(width: 6),
            ],
            Text(
              text,
              style: GoogleFonts.poppins(
                color: AppColors.blue,
                fontWeight: FontWeight.w600,
                fontSize: 14,
                decoration: TextDecoration.underline,
                decorationColor: AppColors.blue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
