import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'reclamation_service.dart';
import 'reclamation_ui.dart';
import 'reclamation_utils.dart';

/// Affiche le détail d'un signalement ou d'un groupe de signalements.
///
/// La valeur retournée est `true` lorsqu'un statut a été modifié et `null`
/// lorsque la fenêtre est simplement fermée.
Future<bool?> afficherResumeReclamations(
  BuildContext context,
  List<Map<String, dynamic>> groupe, {
  required bool modeEmploye,
}) {
  // Évite l'accès à `groupe.first` avec une liste vide.
  if (groupe.isEmpty) return Future<bool?>.value(null);

  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ResumeReclamations(
      // Copie la liste afin qu'une modification externe de celle-ci
      // n'affecte pas la fenêtre pendant son affichage.
      groupe: List<Map<String, dynamic>>.unmodifiable(groupe),
      modeEmploye: modeEmploye,
    ),
  );
}

class _ResumeReclamations extends StatefulWidget {
  const _ResumeReclamations({
    required this.groupe,
    required this.modeEmploye,
  });

  final List<Map<String, dynamic>> groupe;
  final bool modeEmploye;

  @override
  State<_ResumeReclamations> createState() => _ResumeReclamationsState();
}

class _ResumeReclamationsState extends State<_ResumeReclamations> {
  String? _statutEnCours;

  bool get _enCours => _statutEnCours != null;

  Future<void> _changerStatut(String nouveauStatut) async {
    if (_enCours) return;

    setState(() => _statutEnCours = nouveauStatut);

    try {
      final ids = widget.groupe.map(_lireNumeroReclamation).toList(growable: false);

      await ReclamationService.modifierStatutGroupe(
        reclamationNrs: ids,
        nouveauStatut: nouveauStatut,
      );

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;

      setState(() => _statutEnCours = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Impossible de changer le statut : $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  int _lireNumeroReclamation(Map<String, dynamic> reclamation) {
    final valeur = reclamation['reclamation_nr'];

    if (valeur is int) return valeur;
    if (valeur is num) return valeur.toInt();

    final numero = int.tryParse(valeur?.toString() ?? '');
    if (numero != null) return numero;

    throw FormatException(
      'Numéro de réclamation invalide : ${valeur ?? 'absent'}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final premiereReclamation = widget.groupe.first;
    final categorie = categorieParCode(premiereReclamation['categorie']);
    final statut = premiereReclamation['statut']?.toString();
    final statusColor = couleurStatut(statut);
    final nombre = widget.groupe.length;
    final media = MediaQuery.of(context);
    final hauteurDisponible =
        media.size.height - media.viewInsets.bottom - media.padding.top - 20;
    final hauteurMaximale = hauteurDisponible > 200
        ? hauteurDisponible
        : media.size.height;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 14),
          constraints: BoxConstraints(maxHeight: hauteurMaximale),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            boxShadow: const [
              BoxShadow(
                color: Color(0x330D1F3C),
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHandle(),
              _buildHeader(
                categorie: categorie,
                couleur: statusColor,
                nombre: nombre,
              ),
              const Divider(height: 18),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  itemCount: nombre,
                  itemBuilder: (context, index) => _DetailItem(
                    reclamation: widget.groupe[index],
                    numero: nombre > 1 ? index + 1 : null,
                  ),
                ),
              ),
              if (widget.modeEmploye) _buildActions(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHandle() {
    return Container(
      width: 40,
      height: 4,
      margin: const EdgeInsets.only(top: 12, bottom: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  Widget _buildHeader({
    required CategorieReclamation categorie,
    required Color couleur,
    required int nombre,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: couleur.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(categorie.icone, color: couleur, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombre > 1
                      ? '${categorie.libelle} ($nombre signalements)'
                      : categorie.libelle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: darkBlue,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  categorie.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Colors.black.withValues(alpha: 0.62),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Fermer',
            onPressed: _enCours ? null : () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }

  Widget _buildActions() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Sur les écrans étroits, deux boutons par ligne évitent les
          // libellés tronqués, notamment avec une taille de texte élevée.
          final largeurBouton = constraints.maxWidth < 360
              ? (constraints.maxWidth - 8) / 2
              : (constraints.maxWidth - 16) / 3;

          return Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              SizedBox(
                width: largeurBouton,
                child: _boutonStatut(
                  libelle: 'Refuser',
                  statut: ReclamationService.statutRefuse,
                  couleur: statusNotApprovedRed,
                ),
              ),
              SizedBox(
                width: largeurBouton,
                child: _boutonStatut(
                  libelle: 'En cours',
                  statut: ReclamationService.statutEnCours,
                  couleur: statusInProgressAmber,
                ),
              ),
              SizedBox(
                width: largeurBouton,
                child: _boutonStatut(
                  libelle: 'Terminé',
                  statut: ReclamationService.statutResolu,
                  couleur: statusFinishedGreen,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _boutonStatut({
    required String libelle,
    required String statut,
    required Color couleur,
  }) {
    final chargement = _statutEnCours == statut;

    return FilledButton(
      onPressed: _enCours ? null : () => _changerStatut(statut),
      style: FilledButton.styleFrom(
        backgroundColor: couleur,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        minimumSize: const Size(0, 46),
      ),
      child: chargement
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : Text(
              libelle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
    );
  }
}

class _DetailItem extends StatelessWidget {
  const _DetailItem({required this.reclamation, this.numero});

  final Map<String, dynamic> reclamation;
  final int? numero;

  @override
  Widget build(BuildContext context) {
    final statut = reclamation['statut']?.toString();
    final photos = _lirePhotos(reclamation['photos']);
    final description = reclamation['description']?.toString().trim() ?? '';
    final nomRoute = reclamation['route_name']?.toString().trim();

    return Container(
      margin: EdgeInsets.only(bottom: numero != null ? 12 : 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: fieldBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: fieldBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (numero != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        '#$numero',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: darkBlue,
                        ),
                      ),
                    ),
                  buildStatutBadge(statut),
                ],
              ),
              Text(
                libelleDanger(reclamation['danger_level']?.toString()),
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: darkBlue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            descriptionStatut(statut),
            style: TextStyle(
              fontSize: 12.5,
              fontStyle: FontStyle.italic,
              color: Colors.black.withValues(alpha: 0.68),
            ),
          ),
          const SizedBox(height: 10),
          _infoRow(
            Icons.location_on_outlined,
            nomRoute == null || nomRoute.isEmpty
                ? 'Lieu non renseigné'
                : nomRoute,
          ),
          const SizedBox(height: 4),
          _infoRow(
            Icons.my_location_outlined,
            _formaterCoordonnees(
              reclamation['latitude'],
              reclamation['longitude'],
            ),
          ),
          const SizedBox(height: 4),
          _infoRow(
            Icons.schedule_rounded,
            reclamation['date_reclamation'] == null
                ? 'Date non renseignée'
                : formaterDate(
                    reclamation['date_reclamation'],
                    avecHeure: true,
                  ),
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              description,
              style: const TextStyle(fontSize: 13.5, color: darkBlue),
            ),
          ],
          if (photos.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 84,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: photos.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) => _PhotoThumbnail(
                  chemin: photos[index],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: darkBlue.withValues(alpha: 0.7)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, color: darkBlue),
          ),
        ),
      ],
    );
  }
}

List<String> _lirePhotos(dynamic valeur) {
  if (valeur is! List) return const [];

  return valeur
      .whereType<String>()
      .map((chemin) => chemin.trim())
      .where((chemin) => chemin.isNotEmpty)
      .toList(growable: false);
}

String _formaterCoordonnees(dynamic latitude, dynamic longitude) {
  final lat = _lireNombre(latitude);
  final lon = _lireNombre(longitude);

  if (lat == null || lon == null) return 'Coordonnées indisponibles';
  return '${lat.toStringAsFixed(5)}, ${lon.toStringAsFixed(5)}';
}

double? _lireNombre(dynamic valeur) {
  if (valeur is num) return valeur.toDouble();
  return double.tryParse(valeur?.toString() ?? '');
}

class _PhotoThumbnail extends StatefulWidget {
  const _PhotoThumbnail({required this.chemin});

  final String chemin;

  @override
  State<_PhotoThumbnail> createState() => _PhotoThumbnailState();
}

class _PhotoThumbnailState extends State<_PhotoThumbnail> {
  late Future<String> _url;

  @override
  void initState() {
    super.initState();
    _chargerUrl();
  }

  @override
  void didUpdateWidget(covariant _PhotoThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.chemin != widget.chemin) _chargerUrl();
  }

  void _chargerUrl() {
    _url = ReclamationService.urlPhoto(widget.chemin);
  }

  void _reessayer() {
    setState(_chargerUrl);
  }

  Widget _afficherErreur() {
    return ColoredBox(
      color: Colors.black12,
      child: Center(
        child: IconButton(
          tooltip: 'Réessayer le chargement de la photo',
          onPressed: _reessayer,
          icon: const Icon(Icons.refresh_rounded, color: darkBlue),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 84,
        height: 84,
        child: FutureBuilder<String>(
          future: _url,
          builder: (context, snapshot) {
            if (snapshot.hasError ||
                (snapshot.hasData && snapshot.data!.trim().isEmpty)) {
              return _afficherErreur();
            }

            if (snapshot.connectionState != ConnectionState.done ||
                !snapshot.hasData) {
              return const ColoredBox(
                color: Colors.black12,
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              );
            }

            return Image.network(
              snapshot.data!,
              key: ValueKey(snapshot.data),
              fit: BoxFit.cover,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;

                final total = loadingProgress.expectedTotalBytes;
                final progress = total == null
                    ? null
                    : loadingProgress.cumulativeBytesLoaded / total;

                return ColoredBox(
                  color: Colors.black12,
                  child: Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 2,
                      ),
                    ),
                  ),
                );
              },
              errorBuilder: (context, error, stackTrace) => _afficherErreur(),
            );
          },
        ),
      ),
    );
  }
}
