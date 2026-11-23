import 'package:flutter/material.dart';

class AppRouter {
  static Future<T?> push<T>(BuildContext context, Widget page) =>
      Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

  static PageRouteBuilder<T> fade<T>(Widget page) => PageRouteBuilder<T>(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, __, ___) => page,
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
      );

  /// Back to the root route (the AuthGate), which decides what to show.
  static void toRoot(BuildContext context) =>
      Navigator.of(context).popUntil((r) => r.isFirst);
}
