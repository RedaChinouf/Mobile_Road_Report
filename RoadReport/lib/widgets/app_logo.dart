import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_styles.dart';

/// Pin logo + "RoadReport" wordmark.
/// [onDark] makes the "Road" text white for dark/photo backgrounds.
/// [showCircle] adds a white circle behind the pin (defaults to [onDark]).
class AppLogo extends StatelessWidget {
  const AppLogo({
    super.key,
    this.size = 84,
    this.showName = true,
    this.onDark = false,
    this.showCircle,
  });

  final double size;
  final bool showName;
  final bool onDark;
  final bool? showCircle;

  @override
  Widget build(BuildContext context) {
    final circle = showCircle ?? onDark;

    final pin = Hero(
      tag: 'app_logo',
      child: Container(
        width: circle ? size * 1.25 : size,
        height: circle ? size * 1.25 : size,
        padding: EdgeInsets.all(circle ? size * 0.18 : 0),
        decoration: circle
            ? const BoxDecoration(color: Colors.white, shape: BoxShape.circle)
            : null,
        child: Image.asset(
          AppConstants.logoPath,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => Icon(
            Icons.location_on_rounded,
            size: size,
            color: AppColors.primary,
          ),
        ),
      ),
    );

    if (!showName) return pin;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        pin,
        const SizedBox(height: 8),
        Text.rich(
          TextSpan(
            style: TextStyle(
              fontSize: size * 0.4,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.5,
            ),
            children: [
              TextSpan(
                text: 'Road',
                style: TextStyle(
                  color: onDark ? Colors.white : AppColors.primary,
                ),
              ),
              const TextSpan(
                text: 'Report',
                style: TextStyle(color: AppColors.accent),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
