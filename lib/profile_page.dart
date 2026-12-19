import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_colors.dart';

/// Page / Onglet Profil de l'utilisateur connecté.
/// Affiche :
/// - L'avatar et le badge de rôle (Agent RoadAlert ou Citoyen RoadAlert).
/// - L'adresse e-mail du compte connecté.
/// - Un résumé statistique rapide des signalements (Total, En cours, Résolus).
/// - Le bouton de déconnexion sécurisé.
class ProfilePage extends StatelessWidget {
  /// Indique si l'utilisateur connecté est un employé (true) ou un citoyen (false).
  final bool isEmploye;

  /// Prénom et nom issus du profil du citoyen, si celui-ci est disponible.
  final Map<String, dynamic>? clientProfile;

  /// Indique si la déconnexion est actuellement en cours (pour afficher un chargement).
  final bool isLoggingOut;

  /// Liste complète des signalements (permet de calculer les statistiques affichées).
  final List<Map<String, dynamic>> reclamations;

  /// Fonction appelée lorsque l'utilisateur appuie sur "Se déconnecter".
  final VoidCallback onLogout;

  const ProfilePage({
    super.key,
    required this.isEmploye,
    this.clientProfile,
    required this.isLoggingOut,
    required this.reclamations,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    // Récupérer l'adresse e-mail de l'utilisateur actuellement authentifié dans Supabase.
    final String email =
        Supabase.instance.client.auth.currentUser?.email ?? 'E-mail inconnu';

    final nomComplet = [clientProfile?['prenom'], clientProfile?['nom']]
        .whereType<String>()
        .map((partie) => partie.trim())
        .where((partie) => partie.isNotEmpty)
        .join(' ');

    // Calculer les compteurs par statut à partir de la liste des signalements.
    final int total = reclamations.length;
    final int enCours = reclamations
        .where((r) => r['statut'] == 'inprogress')
        .length;
    final int resolus = reclamations
        .where((r) => r['statut'] == 'resolu')
        .length;

    return SafeArea(
      child: SingleChildScrollView(
        // Marge inférieure de 120 px pour ne pas être masqué par la barre de navigation flottante.
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
        child: Column(
          children: [
            const SizedBox(height: 16),

            // ----------------------------------------------------------
            // 1. AVATAR ET RÔLE DE L'UTILISATEUR
            // ----------------------------------------------------------
            const CircleAvatar(
              radius: 42,
              backgroundColor: darkBlue,
              child: Icon(Icons.person_rounded, size: 46, color: amber),
            ),
            const SizedBox(height: 16),

            // En l’absence de nom, afficher le rôle du compte.
            Text(
              isEmploye
                  ? 'Agent RoadAlert'
                  : nomComplet.isNotEmpty
                  ? nomComplet
                  : 'Citoyen RoadAlert',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: darkBlue,
              ),
            ),
            const SizedBox(height: 6),

            // Pilule colorée indiquant le statut du compte.
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: isEmploye
                    ? darkBlue.withValues(alpha: 0.1)
                    : amber.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                isEmploye ? 'Compte Employé Municipal' : 'Compte Citoyen',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: darkBlue,
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Adresse e-mail de connexion.
            Text(
              email,
              style: TextStyle(
                fontSize: 14,
                color: Colors.black.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 28),

            // ----------------------------------------------------------
            // 2. CARTE DE STATISTIQUES RAPIDES
            // ----------------------------------------------------------
            Container(
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Expanded(
                    child: _StatItem(
                      label: 'Total',
                      valeur: '$total',
                      couleur: darkBlue,
                    ),
                  ),
                  _StatDivider(),
                  Expanded(
                    child: _StatItem(
                      label: 'En cours',
                      valeur: '$enCours',
                      couleur: statusInProgressAmber,
                    ),
                  ),
                  _StatDivider(),
                  Expanded(
                    child: _StatItem(
                      label: 'Résolus',
                      valeur: '$resolus',
                      couleur: statusFinishedGreen,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // ----------------------------------------------------------
            // 3. BOUTON DE DÉCONNEXION
            // ----------------------------------------------------------
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                // Désactiver le bouton pendant la déconnexion pour éviter les doubles clics.
                onPressed: isLoggingOut ? null : onLogout,
                style: ElevatedButton.styleFrom(
                  backgroundColor: darkBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: isLoggingOut
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.logout_rounded),
                label: Text(
                  isLoggingOut ? 'Déconnexion en cours...' : 'Se déconnecter',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Widget interne affichant un chiffre statistique et son libellé.
class _StatItem extends StatelessWidget {
  final String label;
  final String valeur;
  final Color couleur;

  const _StatItem({
    required this.label,
    required this.valeur,
    required this.couleur,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          valeur,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: couleur,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: Colors.black.withValues(alpha: 0.6),
          ),
        ),
      ],
    );
  }
}

/// Trait vertical discret séparant deux colonnes de statistiques.
class _StatDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      width: 1,
      color: Colors.black.withValues(alpha: 0.1),
    );
  }
}
