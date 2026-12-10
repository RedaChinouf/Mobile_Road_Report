// Éléments d'interface communs : catégories (avec icônes), badges de statut et de danger.
import 'package:flutter/material.dart';

// Une catégorie de panne : le code est celui enregistré dans la base.
class CategorieReclamation {
  const CategorieReclamation(this.code, this.libelle, this.icone);
  final String code; // valeur stockée dans reclamation.categorie
  final String libelle; // texte affiché à l'écran
  final IconData icone; // icône affichée dans la grille et sur la carte
}

// Les 7 catégories (codes SANS accents, identiques à ceux du SQL).
const List<CategorieReclamation> kCategories = [
  CategorieReclamation(
    'tampon_manquant',
    'Tampon manquant',
    Icons.blur_circular,
  ),
  CategorieReclamation('tranchee', 'Nids de poule', Icons.circle_outlined),
  CategorieReclamation('chute_arbre', 'Chute d\'arbre', Icons.park),
  CategorieReclamation(
    'chaussee_degradee',
    'Chaussée dégradée',
    Icons.add_road,
  ),
  CategorieReclamation(
    'panne_eclairage',
    'Panne d\'éclairage',
    Icons.lightbulb_outline,
  ),
  CategorieReclamation(
    'feu_rouge_en_panne',
    'Feu rouge en panne',
    Icons.traffic,
  ),
  CategorieReclamation('autre', 'Autre', Icons.report_problem_outlined),
];

/// Retrouve une catégorie par son code (si inconnu : "Autre").
CategorieReclamation categorieParCode(dynamic code) {
  return kCategories.firstWhere(
    (c) => c.code == code,
    orElse: () => kCategories.last,
  );
}

/// Texte affiché pour un statut de la base.
String libelleStatut(String? statut) {
  switch (statut) {
    case 'refuser':
      return 'Refusée';
    case 'resolu':
      return 'Résolue';
    case 'inprogress':
    default:
      return 'En cours';
  }
}

/// Couleur associée à un statut.
Color couleurStatut(String? statut) {
  switch (statut) {
    case 'refuser':
      return Colors.red;
    case 'resolu':
      return Colors.green;
    case 'inprogress':
      return Colors.orange;
    default:
      return Colors.grey;
  }
}

/// Petit badge coloré : "Refusée" (rouge), "En cours" (orange), "Résolue" (vert).
Widget buildStatutBadge(String? statut) {
  return Chip(
    label: Text(
      libelleStatut(statut),
      style: const TextStyle(color: Colors.white),
    ),
    backgroundColor: couleurStatut(statut),
    visualDensity: VisualDensity.compact,
  );
}

/// Formate une date Supabase pour un affichage localisé simple.
String formaterDate(dynamic valeur) {
  final date = DateTime.tryParse(valeur?.toString() ?? '');
  if (date == null) return 'Date inconnue';

  final locale = date.toLocal();
  final jour = locale.day.toString().padLeft(2, '0');
  final mois = locale.month.toString().padLeft(2, '0');
  return '$jour/$mois/${locale.year}';
}

/// Texte affiché pour le niveau de danger (bas / moyen / haut).
String libelleDanger(String? danger) {
  switch (danger) {
    case 'bas':
      return 'Danger faible';
    case 'haut':
      return 'Danger élevé';
    default:
      return 'Danger moyen';
  }
}
