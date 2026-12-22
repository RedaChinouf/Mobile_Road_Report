import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'reclamation_ui.dart';
import 'reclamation_utils.dart';

/// Page / Onglet affichant la liste des signalements :
/// - Pour un Citoyen : uniquement ses propres signalements (y compris ceux refusés).
/// - Pour un Employé : tous les signalements accessibles, y compris les refus.
/// Inclut une barre de filtres rapides par statut et le glisser-pour-actualiser.
class MyReclamationsPage extends StatefulWidget {
  /// Indique si l'utilisateur est un employé (change le titre et les filtres affichés).
  final bool isEmploye;

  /// Indique si les données sont en cours de chargement depuis Supabase.
  final bool isLoading;

  /// Liste complète des signalements chargés depuis Supabase.
  final List<Map<String, dynamic>> reclamations;

  /// Fonction déclenchée lorsqu'on appuie sur actualiser ou qu'on tire la liste vers le bas.
  final Future<void> Function() onRefresh;

  /// Fonction déclenchée lorsqu'on clique sur une carte pour la voir sur la carte Mapbox.
  final void Function(Map<String, dynamic> item) onSelectReclamation;

  const MyReclamationsPage({
    super.key,
    required this.isEmploye,
    required this.isLoading,
    required this.reclamations,
    required this.onRefresh,
    required this.onSelectReclamation,
  });

  @override
  State<MyReclamationsPage> createState() => _MyReclamationsPageState();
}

class _MyReclamationsPageState extends State<MyReclamationsPage> {
  // Pour les employés : 'bas', 'moyen' ou 'haut'. Pour les citoyens : statut.
  String _filtre = 'tous';

  @override
  void didUpdateWidget(covariant MyReclamationsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Un filtre de statut ne correspond à aucun niveau de danger.
    if (oldWidget.isEmploye != widget.isEmploye) _filtre = 'tous';
  }

  List<Map<String, dynamic>> get _reclamationsFiltrees {
    if (_filtre == 'tous') return widget.reclamations;

    final champ = widget.isEmploye ? 'danger_level' : 'statut';
    return widget.reclamations.where((r) => r[champ] == _filtre).toList();
  }

  @override
  Widget build(BuildContext context) {
    final liste = _reclamationsFiltrees;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ----------------------------------------------------------
            // 1. EN-TÊTE (TITRE + BOUTON ACTUALISER)
            // ----------------------------------------------------------
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.isEmploye
                        ? 'Tous les signalements'
                        : 'Mes signalements',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: darkBlue,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: widget.isLoading ? null : widget.onRefresh,
                  tooltip: 'Actualiser',
                  icon: const Icon(Icons.refresh_rounded, color: darkBlue),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // ----------------------------------------------------------
            // 2. BARRE DE FILTRES PAR DANGER OU PAR STATUT
            // ----------------------------------------------------------
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterChip(
                    'tous',
                    'Tous (${widget.reclamations.length})',
                  ),
                  const SizedBox(width: 8),
                  if (widget.isEmploye) ...[
                    _buildFilterChip('bas', 'Danger faible'),
                    const SizedBox(width: 8),
                    _buildFilterChip('moyen', 'Danger moyen'),
                    const SizedBox(width: 8),
                    _buildFilterChip('haut', 'Danger élevé'),
                  ] else ...[
                    _buildFilterChip('inprogress', 'En cours'),
                    const SizedBox(width: 8),
                    _buildFilterChip('resolu', 'Résolus'),
                    const SizedBox(width: 8),
                    _buildFilterChip('refuser', 'Refusés'),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            // ----------------------------------------------------------
            // 3. LISTE DES SIGNALEMENTS
            // ----------------------------------------------------------
            Expanded(
              child: widget.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : liste.isEmpty
                  ? Center(
                      child: Text(
                        _filtre == 'tous'
                            ? 'Aucun signalement enregistré.'
                            : 'Aucun signalement dans cette catégorie.',
                        style: TextStyle(
                          color: Colors.black.withValues(alpha: 0.55),
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: widget.onRefresh,
                      child: ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        // Espace en bas pour ne pas passer sous la barre de navigation flottante.
                        padding: const EdgeInsets.only(bottom: 120),
                        itemCount: liste.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = liste[index];
                          final cat = categorieParCode(item['categorie']);
                          final statut = item['statut']?.toString();

                          // Placer le badge sous la rue si la largeur est réduite.
                          final compact =
                              MediaQuery.sizeOf(context).width < 430;
                          final badge = buildStatutBadge(statut, court: true);
                          final lieu = Text(
                            '${item['route_name'] ?? 'Rue inconnue'} · '
                            '${formaterDate(item['date_reclamation'])}',
                          );
                          return Card(
                            elevation: 1,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: ListTile(
                              // Cliquer sur la carte recentre la caméra sur la panne.
                              onTap: () => widget.onSelectReclamation(item),
                              leading: CircleAvatar(
                                backgroundColor: couleurStatut(statut)
                                    .withValues(alpha: 0.14),
                                child: Icon(
                                  cat.icone,
                                  color: couleurStatut(statut),
                                ),
                              ),
                              title: Text(
                                cat.libelle,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: darkBlue,
                                ),
                              ),
                              subtitle: compact
                                  ? Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        lieu,
                                        const SizedBox(height: 4),
                                        badge,
                                      ],
                                    )
                                  : lieu,
                              trailing: compact ? null : badge,
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// Construit une pilule de filtre cliquable (ChoiceChip).
  Widget _buildFilterChip(String codeFiltre, String label) {
    final bool estSelectionne = _filtre == codeFiltre;

    return ChoiceChip(
      label: Text(label),
      selected: estSelectionne,
      selectedColor: darkBlue,
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        color: estSelectionne ? Colors.white : darkBlue,
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: estSelectionne
              ? darkBlue
              : Colors.black.withValues(alpha: 0.15),
        ),
      ),
      onSelected: (_) {
        setState(() => _filtre = codeFiltre);
      },
    );
  }
}
