import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_theme.dart';

/// "RoadAlert" wordmark: Road + Alert in two colours.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, this.fontSize = 36, this.onDark = true});
  final double fontSize;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final base = GoogleFonts.poppins(
        fontSize: fontSize, fontWeight: FontWeight.w700, letterSpacing: -0.5);
    return RichText(
      text: TextSpan(children: [
        TextSpan(
            text: 'Road', style: base.copyWith(color: onDark ? Colors.white : AppColors.navy)),
        TextSpan(
            text: 'Alert',
            style: base.copyWith(color: onDark ? AppColors.yellow : const Color(0xFFFF8F00))),
      ]),
    );
  }
}
