import 'package:flutter/material.dart';
import 'app_colors.dart';

class CategorieReclamation {
  const CategorieReclamation({
    required this.code,
    required this.libelle,
    required this.description,
    required this.icone,
  });

  final String code;
  final String libelle;
  final String description;
  final IconData icone;
}

const List<CategorieReclamation> kCategories = [
  CategorieReclamation(
    code: 'tampon_manquant',
    libelle: 'Tampon manquant',
    description: 'Plaque d\'égout ou regard ouvert représentant un danger sur la voie.',
    icone: Icons.blur_circular,
  ),
  CategorieReclamation(
    code: 'tranchee',
    libelle: 'Tranchée',
    description: 'Ouverture ou fouille sur la chaussée mal rebouchée ou non signalée.',
    icone: Icons.construction,
  ),
  CategorieReclamation(
    code: 'chute_arbre',
    libelle: 'Chute d\'arbre',
    description: 'Arbre ou branche bloquant partiellement ou totalement la circulation.',
    icone: Icons.park,
  ),
  CategorieReclamation(
    code: 'chaussee_degradee',
    libelle: 'Chaussée dégradée',
    description: 'Nid-de-poule profond, affaissement ou revêtement fortement fissuré.',
    icone: Icons.add_road,
  ),
  CategorieReclamation(
    code: 'panne_eclairage',
    libelle: 'Panne d\'éclairage',
    description: 'Lampadaire éteint ou défectueux réduisant la visibilité nocturne.',
    icone: Icons.lightbulb_outline,
  ),
  CategorieReclamation(
    code: 'feu_rouge_en_panne',
    libelle: 'Feu rouge en panne',
    description: 'Signalisation tricolore éteinte ou bloquée à un carrefour.',
    icone: Icons.traffic,
  ),
  CategorieReclamation(
    code: 'autre',
    libelle: 'Autre',
    description: 'Autre obstacle ou anomalie affectant la sécurité routière.',
    icone: Icons.report_problem_outlined,
  ),
];

CategorieReclamation categorieParCode(dynamic code) {
  return kCategories.firstWhere(
    (c) => c.code == code,
    orElse: () => kCategories.last,
  );
}

String libelleStatut(String? statut) {
  switch (statut) {
    case 'refuser':
      return 'Non approuvée';
    case 'resolu':
      return 'Travaux terminés';
    case 'inprogress':
    default:
      return 'En cours de traitement';
  }
}

String descriptionStatut(String? statut) {
  switch (statut) {
    case 'refuser':
      return 'Ce signalement n\'a pas été approuvé après vérification.';
    case 'resolu':
      return 'Les travaux sont terminés et le problème est résolu.';
    case 'inprogress':
    default:
      return 'Signalement validé — équipe en cours d\'intervention.';
  }
}

Color couleurStatut(String? statut) {
  switch (statut) {
    case 'refuser':
      return statusNotApprovedRed;  // Red: Not approved
    case 'resolu':
      return statusFinishedGreen;   // Green: Work finished
    case 'inprogress':
    default:
      return statusInProgressAmber; // Orange: Still working on it
  }
}

Widget buildStatutBadge(String? statut) {
  final Color color = couleurStatut(statut);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: 0.45)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          libelleStatut(statut),
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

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