import 'package:flutter/material.dart';
import 'app_colors.dart';

class AppConstants {
  AppConstants._();

  static const String appName = 'RoadReport';
  static const String tagline = 'Report • Track • Improve';
  static const String logoPath = 'assets/images/logo.png';
  static const String splashBgPath = 'assets/images/splash_bg.png';
}

class AppStyles {
  AppStyles._();

  static const double radius = 14;
  static const double spacing = 16;
  static const double maxFormWidth = 440;

  // Typography scale from the style guide (Poppins is set in main.dart).
  static const TextStyle h1 = TextStyle(
      fontSize: 28, fontWeight: FontWeight.w700, color: AppColors.textPrimary);
  static const TextStyle h2 = TextStyle(
      fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.textPrimary);
  static const TextStyle h3 = TextStyle(
      fontSize: 16, fontWeight: FontWeight.w500, color: AppColors.textPrimary);
  static const TextStyle body = TextStyle(
      fontSize: 14, fontWeight: FontWeight.w400, color: AppColors.textSecondary);
  static const TextStyle caption = TextStyle(
      fontSize: 12, fontWeight: FontWeight.w400, color: AppColors.textSecondary);
  static const TextStyle button = TextStyle(
      fontSize: 16, fontWeight: FontWeight.w600);

  static OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: BorderSide(color: color, width: width),
      );

  static InputDecorationTheme get inputTheme => InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        labelStyle: body,
        floatingLabelStyle: const TextStyle(color: AppColors.accent),
        border: _border(AppColors.border),
        enabledBorder: _border(AppColors.border),
        focusedBorder: _border(AppColors.accent, 1.8),
        errorBorder: _border(AppColors.error),
        focusedErrorBorder: _border(AppColors.error, 1.8),
        errorStyle: const TextStyle(fontSize: 12),
      );
}
