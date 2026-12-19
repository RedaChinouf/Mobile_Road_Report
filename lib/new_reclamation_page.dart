import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import 'app_colors.dart';
import 'reclamation_service.dart';
import 'reclamation_ui.dart';
import 'reclamation_utils.dart';

class NewReclamationPage extends StatefulWidget {
  const NewReclamationPage({super.key, this.onCreated});

  // Fonction appelée après la création réussie
  // pour retourner à la carte du client.
  final VoidCallback? onCreated;

  @override
  State<NewReclamationPage> createState() => _NewReclamationPageState();
}

class _NewReclamationPageState extends State<NewReclamationPage> {
  // Variables et contrôleurs.

  // Contrôleur du champ contenant le nom de la rue.
  final TextEditingController _rue = TextEditingController();

  // Contrôleur du champ de description.
  final TextEditingController _description = TextEditingController();

  // Catégorie choisie par le client.
  // Elle correspond au code défini dans reclamation_ui.dart.
  String? _categorie;

  // Niveau de danger par défaut.
  // Valeurs possibles : bas, moyen, haut.
  String _danger = 'moyen';

  // Coordonnées GPS de la réclamation.
  double? _latitude;
  double? _longitude;

  // Liste contenant les photos compressées au format JPEG.
  // Maximum : 2 photos.
  final List<Uint8List> _photos = [];

  // Indique si la récupération de la position est en cours.
  bool _positionEnCours = false;

  // Indique si la sélection/compression d'une photo est en cours.
  bool _photoEnCours = false;

  // Indique si l'envoi de la réclamation est en cours.
  bool _envoiEnCours = false;

  // Les mêmes limites sont appliquées dans le formulaire et avant l’écriture.
  static const _tailleMaxPhoto = ReclamationService.tailleMaxPhoto;
  static const _niveauxDangerValides = ReclamationService.niveauxDanger;

  String? _derniereRueDetectee;

  @override
  void dispose() {
    _rue.dispose();
    _description.dispose();
    super.dispose();
  }

  // Affichage des messages.

  // Remplacer le message précédent pour garder la dernière information visible.
  void _message(String texte) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(texte),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  // Récupération GPS et détection de la rue.

  Future<void> _utiliserMaPosition() async {
    // Empêcher plusieurs demandes GPS simultanées ou pendant l'envoi.
    if (_positionEnCours || _envoiEnCours) return;

    setState(() {
      _positionEnCours = true;
    });

    try {
      // Vérifier que le service GPS est activé.
      final bool gpsActive = await Geolocator.isLocationServiceEnabled();

      if (!gpsActive) {
        _message('Activez la localisation (GPS) du téléphone.');
        return;
      }

      // Vérifier la permission de localisation.
      LocationPermission permission = await Geolocator.checkPermission();

      // Demander la permission si elle est refusée.
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      // Arrêter si la permission n'est pas accordée.
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        _message(
          'Permission de localisation refusée. '
          'Autorisez-la dans les paramètres du téléphone.',
        );
        return;
      }

      // Récupérer la position actuelle avec un délai maximal pour éviter un blocage infini.
      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      ).timeout(const Duration(seconds: 15));

      if (!mounted) return;

      if (!coordonneesValides(position.latitude, position.longitude)) {
        _message('Coordonnées GPS invalides.');
        return;
      }
      // Conserver le GPS même si la recherche de rue échoue.
      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
        if (_rue.text == _derniereRueDetectee) _rue.clear();
        _derniereRueDetectee = null;
      });

      try {
        final adresses = await Geocoding()
            .placemarkFromCoordinates(position.latitude, position.longitude)
            .timeout(const Duration(seconds: 10));
        if (!mounted) return;
        final rue = adresses.isEmpty ? '' : adresses.first.street?.trim() ?? '';
        if (rue.isEmpty || rue.length > 200) {
          _message('Position obtenue. Saisissez ou vérifiez le nom de la rue.');
        } else if (_rue.text.trim().isEmpty) {
          // Ne pas écraser une rue saisie à la main pendant la recherche.
          _rue.text = rue;
          _derniereRueDetectee = rue;
          _message('Rue détectée : $rue. Vérifiez-la avant l’envoi.');
        } else {
          _message('Rue détectée : $rue. Vérifiez votre saisie.');
        }
      } catch (_) {
        _message('Position obtenue. Saisissez ou vérifiez le nom de la rue.');
      }
    } on TimeoutException {
      _message(
        'Délai GPS dépassé. Déplacez-vous dans une zone dégagée et réessayez.',
      );
    } catch (e) {
      // Erreur générale de récupération GPS.
      _message('Impossible de récupérer la position : $e');
    } finally {
      // Réactiver le bouton si la page existe encore.
      if (mounted) {
        setState(() {
          _positionEnCours = false;
        });
      }
    }
  }

  // Compression JPEG avec limite de 5 Mo.

  /// Compresse une image en JPEG.
  ///
  /// Toutes les images sont converties en JPEG sans métadonnées EXIF,
  /// même si le fichier original est déjà petit.
  ///
  /// Si la photo dépasse 5 Mo, la qualité et les dimensions
  /// sont réduites progressivement.
  Future<Uint8List?> _compresserPhoto(String chemin) async {
    int qualite = 90;
    int dimensionMax = 1600;

    // La compression peut échouer si le fichier est illisible.
    Uint8List? resultat = await FlutterImageCompress.compressWithFile(
      chemin,
      minWidth: dimensionMax,
      minHeight: dimensionMax,
      quality: qualite,
      format: CompressFormat.jpeg,
      keepExif: false,
    );

    if (resultat == null) {
      return null;
    }

    // Chaque tentative repart de l’original pour éviter de cumuler les pertes.
    Uint8List imageValide = resultat;

    // Tant que l'image dépasse 5 Mo,
    // réduire la qualité et les dimensions.
    while (imageValide.length > _tailleMaxPhoto && qualite > 20) {
      qualite -= 15;
      dimensionMax = (dimensionMax * 0.8).round();

      resultat = await FlutterImageCompress.compressWithFile(
        chemin,
        minWidth: dimensionMax,
        minHeight: dimensionMax,
        quality: qualite,
        format: CompressFormat.jpeg,
        keepExif: false,
      );

      if (resultat == null) {
        return null;
      }

      imageValide = resultat;
    }

    // Vérifier une dernière fois la taille.
    if (imageValide.length > _tailleMaxPhoto) {
      throw Exception(
        'La photo dépasse encore la limite de 5 Mo '
        'après compression.',
      );
    }

    return imageValide;
  }

  // Ajout d'une photo.

  Future<void> _ajouterPhoto() async {
    if (_envoiEnCours || _photoEnCours) return;

    // Limiter le nombre de photos à deux.
    if (_photos.length >= 2) {
      _message('Deux photos maximum.');
      return;
    }

    // Choisir la caméra ou la galerie.
    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (contexte) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Ajouter une photo',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: darkBlue,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera, color: darkBlue),
              title: const Text('Prendre une photo'),
              onTap: () {
                Navigator.of(contexte).pop(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: darkBlue),
              title: const Text('Choisir dans la galerie'),
              onTap: () {
                Navigator.of(contexte).pop(ImageSource.gallery);
              },
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );

    // Si le client ferme le menu ou que la page n'est plus montée, arrêter.
    if (source == null || !mounted) return;

    setState(() {
      _photoEnCours = true;
    });

    try {
      // Ouvrir la caméra ou la galerie.
      final XFile? fichier = await ImagePicker().pickImage(source: source);

      // Le client peut annuler la sélection.
      if (fichier == null || !mounted) return;

      // Convertir et compresser l'image en JPEG.
      final Uint8List? octets = await _compresserPhoto(fichier.path);

      // Vérifier que la compression a réussi.
      if (octets == null || octets.isEmpty) {
        _message('Photo illisible ou compression impossible.');
        return;
      }

      // Vérifier que la page existe toujours.
      if (!mounted) return;

      // Re-vérifier la limite avant l'ajout.
      if (_photos.length >= 2) {
        _message('Deux photos maximum.');
        return;
      }

      // Ajouter la photo compressée à la liste.
      setState(() {
        _photos.add(octets);
      });

      // Informer le client de la taille finale.
      final double tailleMo = octets.length / (1024 * 1024);

      _message('Photo ajoutée (${tailleMo.toStringAsFixed(2)} Mo).');
    } catch (e) {
      _message('Impossible de récupérer ou compresser la photo : $e');
    } finally {
      if (mounted) {
        setState(() {
          _photoEnCours = false;
        });
      }
    }
  }

  // Suppression d'une photo.

  void _supprimerPhoto(int index) {
    if (_envoiEnCours || _photoEnCours) return;
    if (index < 0 || index >= _photos.length) return;

    setState(() {
      _photos.removeAt(index);
    });
  }

  // Validation et envoi de la réclamation.

  Future<void> _envoyer() async {
    if (_envoiEnCours || _photoEnCours || _positionEnCours) return;

    // Vérifier la catégorie.
    if (_categorie == null || _categorie!.trim().isEmpty) {
      _message('Choisissez la catégorie de la panne.');
      return;
    }

    // Vérifier le nom de rue.
    final String rueNettoyee = _rue.text.trim();
    if (rueNettoyee.length < 2) {
      _message('Saisissez ou vérifiez le nom de la rue.');
      return;
    }

    // Vérifier que la position GPS existe et est valide.
    if (!coordonneesValides(_latitude, _longitude)) {
      _message('Utilisez votre position pour localiser la panne.');
      return;
    }

    // Vérifier le niveau de danger.
    if (!_niveauxDangerValides.contains(_danger)) {
      _message('Niveau de danger invalide.');
      return;
    }

    // Vérifier le nombre et la taille des photos.
    if (_photos.length > 2) {
      _message('Deux photos maximum.');
      return;
    }
    for (final photo in _photos) {
      if (photo.isEmpty || photo.length > _tailleMaxPhoto) {
        _message('Une photo est invalide ou dépasse 5 Mo.');
        return;
      }
    }

    // Désactiver les contrôles pendant l'envoi.
    setState(() {
      _envoiEnCours = true;
    });

    try {
      // Appeler le service Supabase avec une copie non modifiable des photos.
      await ReclamationService.creerReclamation(
        longitude: _longitude!,
        latitude: _latitude!,
        routeName: rueNettoyee,
        categorie: _categorie!,
        photos: List<Uint8List>.unmodifiable(_photos),
        description: _description.text.trim(),
        dangerLevel: _danger,
      );

      if (!mounted) return;

      // Afficher la confirmation.
      _message('Réclamation envoyée. Merci !');

      // Informer la page principale
      // que la réclamation a été créée.
      final apresCreation = widget.onCreated;
      if (apresCreation != null) {
        apresCreation();
      } else {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      // Afficher l'erreur si l'enregistrement échoue.
      _message('Envoi impossible : $e');
    } finally {
      // Réactiver le bouton si la page existe encore.
      if (mounted) {
        setState(() {
          _envoiEnCours = false;
        });
      }
    }
  }

  // Titre et aide de chaque section

  Widget _buildSectionTitle(String title, String subtitle, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: amber.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, color: darkBlue, size: 21),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: darkBlue,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 12, color: Colors.blueGrey),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Présentation des cartes

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFE8EDF5)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.025),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }

  // Présentation des champs de saisie

  InputDecoration _inputDecoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: Colors.blueGrey, size: 21),
      filled: true,
      fillColor: const Color(0xFFF7F9FC),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: Color(0xFFE8EDF5)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: darkBlue, width: 1.5),
      ),
      contentPadding: const EdgeInsets.all(16),
    );
  }

  // Formulaire de signalement

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_envoiEnCours,
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F7FC),

        // Titre de la page
        appBar: AppBar(
          elevation: 0,
          backgroundColor: darkBlue,
          foregroundColor: Colors.white,
          centerTitle: false,
          title: const Text(
            'Nouveau signalement',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
          ),
        ),

        body: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            // Présentation
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [darkBlue, darkBlue.withValues(alpha: 0.85)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Signalez un problème',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Aidez-nous à améliorer votre ville '
                          'en signalant les problèmes rencontrés.',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 13,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.report_problem_outlined,
                      color: Colors.white,
                      size: 35,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Catégorie
            _buildSectionTitle(
              'Type de problème',
              'Sélectionnez la catégorie correspondante',
              Icons.category_outlined,
            ),

            const SizedBox(height: 12),

            Container(
              padding: const EdgeInsets.all(14),
              decoration: _cardDecoration(),
              child: Wrap(
                spacing: 9,
                runSpacing: 10,
                children: [
                  for (final c in kCategories)
                    ChoiceChip(
                      avatar: Icon(
                        c.icone,
                        size: 18,
                        color: _categorie == c.code
                            ? darkBlue
                            : Colors.blueGrey,
                      ),
                      label: Text(c.libelle),
                      selected: _categorie == c.code,
                      selectedColor: amber.withValues(alpha: 0.35),
                      backgroundColor: const Color(0xFFF4F7FC),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: _categorie == c.code
                              ? amber
                              : Colors.transparent,
                        ),
                      ),
                      onSelected: _envoiEnCours
                          ? null
                          : (_) {
                              setState(() => _categorie = c.code);
                            },
                    ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Localisation
            _buildSectionTitle(
              'Localisation',
              'Vérifiez la rue détectée ou saisissez-la manuellement.',
              Icons.location_on_outlined,
            ),

            const SizedBox(height: 12),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: _cardDecoration(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _rue,
                    enabled: !_envoiEnCours,
                    maxLength: 200,
                    decoration: _inputDecoration(
                      'Nom de la rue',
                      Icons.signpost_outlined,
                    ),
                  ),

                  const SizedBox(height: 14),

                  InkWell(
                    onTap: (_positionEnCours || _envoiEnCours)
                        ? null
                        : _utiliserMaPosition,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F5FF),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.blue.withValues(alpha: 0.15),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: _positionEnCours
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.my_location,
                                    color: darkBlue,
                                  ),
                          ),

                          const SizedBox(width: 12),

                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _positionEnCours
                                      ? 'Recherche de la position et de la rue…'
                                      : _latitude == null
                                      ? 'Position GPS et rue'
                                      : 'Position récupérée',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: darkBlue,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _latitude == null
                                      ? 'Appuyez pour détecter votre position et votre rue'
                                      : '${_latitude!.toStringAsFixed(5)}, '
                                            '${_longitude!.toStringAsFixed(5)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.blueGrey,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          if (!_positionEnCours)
                            const Icon(
                              Icons.arrow_forward_ios,
                              size: 15,
                              color: darkBlue,
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Photos
            _buildSectionTitle(
              'Photos (${_photos.length}/2)',
              'Ajoutez jusqu’à 2 photos du problème',
              Icons.photo_library_outlined,
            ),

            const SizedBox(height: 12),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: _cardDecoration(),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (int i = 0; i < _photos.length; i++)
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.memory(
                            _photos[i],
                            width: 105,
                            height: 105,
                            fit: BoxFit.cover,
                          ),
                        ),

                        if (!_envoiEnCours && !_photoEnCours)
                          Positioned(
                            top: 5,
                            right: 5,
                            child: InkWell(
                              onTap: () => _supprimerPhoto(i),
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close,
                                  size: 16,
                                  color: Colors.red,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),

                  if (_photos.length < 2)
                    InkWell(
                      onTap: (_envoiEnCours || _photoEnCours)
                          ? null
                          : _ajouterPhoto,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        width: 105,
                        height: 105,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF4F7FC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: fieldBorder),
                        ),
                        child: _photoEnCours
                            ? const Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.add_a_photo_outlined,
                                    size: 28,
                                    color: darkBlue,
                                  ),
                                  SizedBox(height: 7),
                                  Text(
                                    'Ajouter',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: darkBlue,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Description
            _buildSectionTitle(
              'Description',
              'Décrivez brièvement le problème (facultatif)',
              Icons.description_outlined,
            ),

            const SizedBox(height: 12),

            Container(
              padding: const EdgeInsets.all(14),
              decoration: _cardDecoration(),
              child: TextField(
                controller: _description,
                enabled: !_envoiEnCours,
                maxLines: 4,
                maxLength: 1000,
                textAlignVertical: TextAlignVertical.top,
                decoration: InputDecoration(
                  hintText: 'Décrivez le problème ici...',
                  filled: true,
                  fillColor: const Color(0xFFF7F9FC),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: const BorderSide(color: Color(0xFFE8EDF5)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: const BorderSide(color: darkBlue, width: 1.5),
                  ),
                  contentPadding: const EdgeInsets.all(16),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Niveau de danger
            _buildSectionTitle(
              'Niveau de danger',
              'Évaluez la gravité de la situation',
              Icons.warning_amber_rounded,
            ),

            const SizedBox(height: 12),

            Container(
              padding: const EdgeInsets.all(12),
              decoration: _cardDecoration(),
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const <ButtonSegment<String>>[
                  ButtonSegment<String>(
                    value: 'bas',
                    label: Text('Bas'),
                    icon: Icon(Icons.check_circle_outline),
                  ),
                  ButtonSegment<String>(
                    value: 'moyen',
                    label: Text('Moyen'),
                    icon: Icon(Icons.error_outline),
                  ),
                  ButtonSegment<String>(
                    value: 'haut',
                    label: Text('Haut'),
                    icon: Icon(Icons.warning_amber),
                  ),
                ],
                selected: {_danger},
                onSelectionChanged: _envoiEnCours
                    ? null
                    : (valeurs) {
                        setState(() => _danger = valeurs.first);
                      },
              ),
            ),

            const SizedBox(height: 30),

            // Envoi du signalement
            SizedBox(
              height: 58,
              child: ElevatedButton(
                onPressed: (_envoiEnCours || _photoEnCours || _positionEnCours)
                    ? null
                    : _envoyer,
                style: ElevatedButton.styleFrom(
                  backgroundColor: amber,
                  foregroundColor: darkBlue,
                  disabledBackgroundColor: amber.withValues(alpha: 0.5),
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: _envoiEnCours
                      ? const SizedBox(
                          key: ValueKey('loading'),
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: darkBlue,
                          ),
                        )
                      : const FittedBox(
                          fit: BoxFit.scaleDown,
                          key: ValueKey('send'),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.send_rounded),
                              SizedBox(width: 10),
                              Text(
                                'Envoyer le signalement',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
