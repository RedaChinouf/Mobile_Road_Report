import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

void showSnack(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? AppColors.danger : AppColors.navy,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ));
}

String _two(int n) => n.toString().padLeft(2, '0');
String formatDate(DateTime d) => '${_two(d.day)}/${_two(d.month)}/${d.year}';
String formatDateTime(DateTime d) => '${formatDate(d)} ${_two(d.hour)}:${_two(d.minute)}';

String firstName(String fullName) {
  final s = fullName.trim();
  if (s.isEmpty) return '';
  return s.split(RegExp(r'\s+')).first;
}

String initials(String fullName, [String fallback = '?']) {
  final parts = fullName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return fallback;
  if (parts.length == 1) return parts.first[0].toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}
