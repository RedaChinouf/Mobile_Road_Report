class Validators {
  static final _email = RegExp(r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$');

  static String? email(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return 'Veuillez saisir votre e-mail.';
    if (s.length > 254 || !_email.hasMatch(s)) return 'Adresse e-mail invalide.';
    return null;
  }

  static String? loginPassword(String? v) {
    if (v == null || v.isEmpty) return 'Veuillez saisir votre mot de passe.';
    return null;
  }

  /// At least 8 chars, one letter and one digit.
  static String? newPassword(String? v) {
    if (v == null || v.isEmpty) return 'Veuillez saisir un mot de passe.';
    if (v.length < 8) return 'Minimum 8 caractères.';
    if (v.length > 72) return 'Maximum 72 caractères.';
    if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) {
      return 'Utilisez au moins une lettre et un chiffre.';
    }
    return null;
  }

  static String? confirmPassword(String? v, String original) {
    if (v == null || v.isEmpty) return 'Veuillez confirmer le mot de passe.';
    if (v != original) return 'Les mots de passe ne correspondent pas.';
    return null;
  }

  static String? fullName(String? v) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return 'Veuillez saisir votre nom complet.';
    if (s.length < 2) return 'Nom trop court.';
    if (s.length > 120) return 'Nom trop long.';
    return null;
  }

  static String? title(String? v) {
    final s = (v ?? '').trim();
    if (s.length < 5) return 'Le titre doit contenir au moins 5 caractères.';
    if (s.length > 100) return 'Le titre est limité à 100 caractères.';
    return null;
  }

  static String? description(String? v) {
    final s = (v ?? '').trim();
    if (s.length < 10) return 'Décrivez le problème (10 caractères minimum).';
    if (s.length > 1000) return 'La description est limitée à 1000 caractères.';
    return null;
  }
}
