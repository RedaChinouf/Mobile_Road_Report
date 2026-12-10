// lib/app_colors.dart
// Couleurs partagées de l'application (déplacées depuis signup_page.dart
// pour éviter les imports circulaires entre les écrans).
import 'package:material_ui/material_ui.dart';

// Colors
const Color darkBlue = Color(0xFF0D1F3C);
const Color amber = Color(0xFFFFAB00);
const Color fieldBackground = Color(0xFFF4F7FD);
const Color fieldBorder = Color(0xFFDDE5F2);
// COUPÉES dans signup_page.dart : darkBlue, amber, fieldBackground, fieldBorder.
// (Exemple de forme : const Color darkBlue = Color(0xFF0B1B3A);)

const Color statusNotApprovedRed = Color(0xFFE53935);
const Color statusInProgressAmber = Color(0xFFF57C00);
const Color statusFinishedGreen = Color(0xFF2E7D32);