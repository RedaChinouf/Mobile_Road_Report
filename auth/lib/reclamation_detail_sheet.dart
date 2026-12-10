import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'reclamation_service.dart';
import 'reclamation_ui.dart';

/// Ouvre la fenêtre modale glissante en bas de l'écran (BottomSheet)
/// affichant le résumé détaillé d'un signalement (ou d'un groupe proche).
/// Retourne `true` si un employé a modifié un statut (pour recharger la carte).
Future<bool?> ouvrirFenetreResumeReclamation({
  required BuildContext context,
  required List<Map<String, dynamic>> groupe,
  required bool isEmploye,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetContext) =>
        _ReclamationDetailSheet(groupe: groupe, isEmploye: isEmploye),
  );
}

/// Contenu interne de la fenêtre résumé.
class _ReclamationDetailSheet extends StatefulWidget {
  final List<Map<String, dynamic>> groupe;
  final bool isEmploye;

  const _ReclamationDetailSheet({
    required this.groupe,
    required this.isEmploye,
  });

  @override
  State<_ReclamationDetailSheet> createState() =>
      _ReclamationDetailSheetState();
}

class _ReclamationDetailSheetState extends State<_ReclamationDetailSheet> {
  // Empêche l'employé de cliquer sur plusieurs boutons pendant la sauvegarde.
  bool _isUpdating = false;

  /// Envoie la modification de statut à Supabase via ReclamationService.
  Future<void> _changerStatut(
    Map<String, dynamic> reclamation,
    String nouveauStatut,
  ) async {
    final reclamationNr = reclamation['reclamation_nr'];
    if (reclamationNr is! num) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Numéro de signalement invalide.')),
      );
      return;
    }

    setState(() => _isUpdating = true);
    try {
      await ReclamationService.modifierStatut(
        reclamationNr: reclamationNr.toInt(),
        nouveauStatut: nouveauStatut,
      );
      if (!mounted) return;
      // Ferme la fenêtre en renvoyant `true` pour déclencher le rechargement de la carte.
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUpdating = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Erreur de mise à jour : $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Petite barre grise en haut indiquant que la fenêtre peut glisser.
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),

              // Titre de la fenêtre (singulier ou pluriel selon le regroupement).
              Text(
                widget.groupe.length == 1
                    ? 'Détail du signalement'
                    : '${widget.groupe.length} signalements à proximité',
                style: const TextStyle(
                  color: darkBlue,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 14),

              // Afficher chaque réclamation du groupe.
              for (final reclamation in widget.groupe)
                _buildReclamationCard(reclamation),
            ],
          ),
        ),
      ),
    );
  }

  /// Construit la fiche complète d'une réclamation individuelle.
  Widget _buildReclamationCard(Map<String, dynamic> reclamation) {
    final categorie = categorieParCode(reclamation['categorie']);
    final statut = reclamation['statut'] as String?;
    final latitude = reclamation['latitude'];
    final longitude = reclamation['longitude'];
    final photos = reclamation['photos'];

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Ligne 1 : Icône + Nom de la catégorie + Badge de statut.
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: couleurStatut(statut).withValues(alpha: 0.14),
                child: Icon(
                  categorie.icone,
                  color: couleurStatut(statut),
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  categorie.libelle,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: darkBlue,
                  ),
                ),
              ),
              buildStatutBadge(statut),
            ],
          ),
          const SizedBox(height: 10),

          // Informations textuelles détaillées.
          Text('Adresse : ${reclamation['route_name'] ?? 'Non précisée'}'),
          Text(
            'Danger : '
            '${libelleDanger(reclamation['danger_level'] as String?)}',
          ),
          Text('Date : ${formaterDate(reclamation['date_reclamation'])}'),
          if (reclamation['description']?.toString().isNotEmpty == true)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Description : ${reclamation['description']}'),
            ),
          if (latitude is num && longitude is num)
            Text(
              'Position : ${latitude.toStringAsFixed(5)}, '
              '${longitude.toStringAsFixed(5)}',
              style: TextStyle(
                fontSize: 12.5,
                color: Colors.black.withValues(alpha: 0.6),
              ),
            ),

          // Galerie des photos privées (cliquables pour agrandir).
          if (photos is List && photos.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final photo in photos.whereType<String>())
                    _buildPhotoThumbnail(photo),
                ],
              ),
            ),

          // Boutons d'action réservés uniquement aux employés.
          if (widget.isEmploye) ...[
            const SizedBox(height: 14),
            const Text(
              'Modifier le statut :',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: darkBlue,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in const [
                  (
                    'inprogress',
                    'En cours',
                    Icons.autorenew_rounded,
                    statusInProgressAmber,
                  ),
                  (
                    'resolu',
                    'Résolue',
                    Icons.check_circle_outline_rounded,
                    statusFinishedGreen,
                  ),
                  (
                    'refuser',
                    'Refusée',
                    Icons.cancel_outlined,
                    statusNotApprovedRed,
                  ),
                ])
                  if (statut == entry.$1)
                    FilledButton.icon(
                      onPressed: null,
                      style: FilledButton.styleFrom(
                        disabledBackgroundColor: entry.$4,
                        disabledForegroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: Icon(entry.$3, size: 18),
                      label: Text(entry.$2),
                    )
                  else
                    OutlinedButton.icon(
                      onPressed: _isUpdating
                          ? null
                          : () => _changerStatut(reclamation, entry.$1),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: entry.$4,
                        side: BorderSide(color: entry.$4, width: 1.4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: Icon(entry.$3, size: 18),
                      label: Text(
                        entry.$2,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
              ],
            ),
          ],

          const Padding(padding: EdgeInsets.only(top: 12), child: Divider()),
        ],
      ),
    );
  }

  /// Charge une URL signée temporaire depuis Supabase Storage et affiche la miniature.
  /// Cliquer sur la miniature l'affiche en grand dans une boîte de dialogue.
  Widget _buildPhotoThumbnail(String path) {
    return FutureBuilder<String>(
      future: ReclamationService.urlPhoto(path),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Icon(Icons.broken_image_outlined, size: 40);
        }
        if (!snapshot.hasData) {
          return const SizedBox(
            width: 88,
            height: 88,
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        final url = snapshot.data!;
        return GestureDetector(
          onTap: () {
            showDialog(
              context: context,
              builder: (_) => Dialog(
                backgroundColor: Colors.transparent,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: InteractiveViewer(
                    child: Image.network(url, fit: BoxFit.contain),
                  ),
                ),
              ),
            );
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network(
              url,
              width: 96,
              height: 96,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  const Icon(Icons.broken_image_outlined),
            ),
          ),
        );
      },
    );
  }
}
