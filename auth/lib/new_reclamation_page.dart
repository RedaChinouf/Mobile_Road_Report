import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import 'app_colors.dart';
import 'reclamation_service.dart';
import 'reclamation_ui.dart';

class NewReclamationPage extends StatefulWidget {
  const NewReclamationPage({
    super.key,
    required this.onCreated,
  });

  // Fonction appelée après la création réussie
  // pour retourner à la carte du client.
  final VoidCallback onCreated;

  @override
  State<NewReclamationPage> createState() =>
      _NewReclamationPageState();
}

class _NewReclamationPageState extends State<NewReclamationPage> {
  // ----------------------------------------------------------
  // 1. VARIABLES ET CONTRÔLEURS
  // ----------------------------------------------------------

  // Instance du service de géocodage (geocoding ^5.0.1).
  final Geocoding _geocoding = Geocoding();

  // Contrôleur du champ contenant le nom de la rue.
  final TextEditingController _rue = TextEditingController();

  // Contrôleur du champ de description.
  final TextEditingController _description =
      TextEditingController();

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

  // Taille maximale autorisée pour chaque photo : 5 Mo.
  static const int _tailleMaxPhoto = 5 * 1024 * 1024;

  // Valeurs autorisées pour le niveau de danger (sécurité DB).
  static const Set<String> _niveauxDangerValides = {
    'bas',
    'moyen',
    'haut',
  };

  // ----------------------------------------------------------
  // 2. LIBÉRATION DES CONTRÔLEURS
  // ----------------------------------------------------------

  @override
  void dispose() {
    _rue.dispose();
    _description.dispose();
    super.dispose();
  }

  // ----------------------------------------------------------
  // 3. AFFICHAGE DES MESSAGES
  // ----------------------------------------------------------

  // Affiche un message temporaire en bas de l'écran.
  void _message(String texte) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(texte),
        ),
      );
  }

  // ----------------------------------------------------------
  // 4. RÉCUPÉRATION GPS ET DÉTECTION DE LA RUE
  // ----------------------------------------------------------

  Future<void> _utiliserMaPosition() async {
    // Empêcher plusieurs demandes GPS simultanées ou pendant l'envoi.
    if (_positionEnCours || _envoiEnCours) return;

    setState(() {
      _positionEnCours = true;
    });

    try {
      // Vérifier que le service GPS est activé.
      final bool gpsActive =
          await Geolocator.isLocationServiceEnabled();

      if (!gpsActive) {
        _message(
          'Active la localisation (GPS) du téléphone.',
        );
        return;
      }

      // Vérifier la permission de localisation.
      LocationPermission permission =
          await Geolocator.checkPermission();

      // Demander la permission si elle est refusée.
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      // Arrêter si la permission n'est pas accordée.
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _message(
          'Permission de localisation refusée. '
          'Autorise-la dans les paramètres du téléphone.',
        );
        return;
      }

      // Récupérer la position actuelle avec un timeout pour éviter un blocage infini.
      final Position position =
          await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      ).timeout(const Duration(seconds: 15));

      if (!mounted) return;

      // Sauvegarder les coordonnées GPS.
      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
      });

      // --------------------------------------------------------
      // Géocodage inversé :
      // transformer les coordonnées GPS en adresse.
      // --------------------------------------------------------

      try {
        final List<Placemark> adresses = await _geocoding
            .placemarkFromCoordinates(
              position.latitude,
              position.longitude,
            )
            .timeout(const Duration(seconds: 10));

        // Vérifier si le service a retourné une adresse.
        if (adresses.isNotEmpty) {
          final Placemark adresse = adresses.first;

          // Le champ street peut contenir le numéro
          // et le nom de la rue selon le service utilisé.
          final String nomRue =
              adresse.street?.trim() ?? '';

          if (nomRue.isNotEmpty && mounted) {
            setState(() {
              _rue.text = nomRue;
            });

            _message(
              'Rue détectée : $nomRue. '
              'Vérifie-la avant l’envoi.',
            );
          } else {
            _message(
              'Position obtenue, mais rue introuvable. '
              'Saisis le nom manuellement.',
            );
          }
        } else {
          _message(
            'Position obtenue, mais aucune adresse trouvée. '
            'Saisis la rue manuellement.',
          );
        }
      } catch (_) {
        // Une erreur d'adresse ne doit pas annuler
        // la récupération des coordonnées GPS.
        _message(
          'GPS obtenu, mais nom de rue indisponible. '
          'Saisis-le manuellement.',
        );
      }
    } on TimeoutException {
      _message(
        'Délai GPS dépassé. Déplace-toi dans une zone dégagée et réessaie.',
      );
    } catch (e) {
      // Erreur générale de récupération GPS.
      _message(
        'Impossible de récupérer la position : $e',
      );
    } finally {
      // Réactiver le bouton si la page existe encore.
      if (mounted) {
        setState(() {
          _positionEnCours = false;
        });
      }
    }
  }

  // ----------------------------------------------------------
  // 5. COMPRESSION JPEG AVEC LIMITE DE 5 MO
  // ----------------------------------------------------------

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

    // Première compression stockée dans une variable temporaire nullable.
    Uint8List? resultat =
        await FlutterImageCompress.compressWithFile(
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

    // Variable non nullable garantie pour la boucle et la vérification finale.
    Uint8List imageValide = resultat;

    // Tant que l'image dépasse 5 Mo,
    // réduire la qualité et les dimensions.
    while (imageValide.length > _tailleMaxPhoto &&
        qualite > 20) {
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

  // ----------------------------------------------------------
  // 6. AJOUT D'UNE PHOTO
  // ----------------------------------------------------------

  Future<void> _ajouterPhoto() async {
    if (_envoiEnCours || _photoEnCours) return;

    // Limiter le nombre de photos à deux.
    if (_photos.length >= 2) {
      _message('Deux photos maximum.');
      return;
    }

    // Afficher le choix caméra ou galerie.
    final ImageSource? source =
        await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (contexte) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Prendre une photo avec la caméra.
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Prendre une photo'),
              onTap: () {
                Navigator.of(contexte).pop(
                  ImageSource.camera,
                );
              },
            ),

            // Sélectionner une photo dans la galerie.
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text(
                'Choisir dans la galerie',
              ),
              onTap: () {
                Navigator.of(contexte).pop(
                  ImageSource.gallery,
                );
              },
            ),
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
      final XFile? fichier =
          await ImagePicker().pickImage(
        source: source,
      );

      // Le client peut annuler la sélection.
      if (fichier == null) return;

      // Convertir et compresser l'image en JPEG.
      final Uint8List? octets =
          await _compresserPhoto(fichier.path);

      // Vérifier que la compression a réussi.
      if (octets == null) {
        _message(
          'Photo illisible ou compression impossible.',
        );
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
      final double tailleMo =
          octets.length / (1024 * 1024);

      _message(
        'Photo ajoutée (${tailleMo.toStringAsFixed(2)} Mo).',
      );
    } catch (e) {
      _message(
        'Impossible de récupérer ou compresser la photo : $e',
      );
    } finally {
      if (mounted) {
        setState(() {
          _photoEnCours = false;
        });
      }
    }
  }

  // ----------------------------------------------------------
  // 7. SUPPRESSION D'UNE PHOTO
  // ----------------------------------------------------------

  void _supprimerPhoto(int index) {
    if (_envoiEnCours || _photoEnCours) return;
    if (index < 0 || index >= _photos.length) return;

    setState(() {
      _photos.removeAt(index);
    });
  }

  // ----------------------------------------------------------
  // 8. VALIDATION ET ENVOI DE LA RÉCLAMATION
  // ----------------------------------------------------------

  bool _coordonneesValides(double? lat, double? lng) {
    if (lat == null || lng == null) return false;
    if (!lat.isFinite || !lng.isFinite) return false;
    return lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180;
  }

  Future<void> _envoyer() async {
    if (_envoiEnCours || _photoEnCours) return;

    // Vérifier la catégorie.
    if (_categorie == null || _categorie!.trim().isEmpty) {
      _message('Choisis la catégorie de la panne.');
      return;
    }

    // Vérifier le nom de rue.
    final String rueNettoyee = _rue.text.trim();
    if (rueNettoyee.length < 2) {
      _message('Écris ou vérifie le nom de la rue.');
      return;
    }

    // Vérifier que la position GPS existe et est valide.
    if (!_coordonneesValides(_latitude, _longitude)) {
      _message(
        'Utilise ta position pour localiser la panne.',
      );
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
        _message(
          'Une photo est invalide ou dépasse 5 Mo.',
        );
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
      widget.onCreated();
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

  // ----------------------------------------------------------
  // 9. CONSTRUCTION DE L'INTERFACE
  // ----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Barre supérieure.
      appBar: AppBar(
        title: const Text('Nouvelle réclamation'),
        backgroundColor: darkBlue,
        foregroundColor: Colors.white,
      ),

      // Formulaire défilant verticalement.
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ----------------------------------------------------
          // CATÉGORIE DE LA PANNE
          // ----------------------------------------------------

          const Text(
            'Catégorie',
            style: TextStyle(
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          // Afficher les catégories définies dans
          // reclamation_ui.dart.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in kCategories)
                ChoiceChip(
                  avatar: Icon(
                    c.icone,
                    size: 18,
                  ),
                  label: Text(c.libelle),
                  selected: _categorie == c.code,
                  onSelected: _envoiEnCours
                      ? null
                      : (_) {
                          setState(() {
                            _categorie = c.code;
                          });
                        },
                ),
            ],
          ),

          const SizedBox(height: 16),

          // ----------------------------------------------------
          // NOM DE LA RUE
          // ----------------------------------------------------

          TextField(
            controller: _rue,
            enabled: !_envoiEnCours,
            maxLength: 200,
            decoration: const InputDecoration(
              labelText: 'Nom de la rue',
              hintText:
                  'Rue détectée ou saisie manuellement',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.location_on),
              counterText: '',
            ),
          ),

          const SizedBox(height: 16),

          // ----------------------------------------------------
          // BOUTON GPS
          // ----------------------------------------------------

          OutlinedButton.icon(
            onPressed: (_positionEnCours || _envoiEnCours)
                ? null
                : _utiliserMaPosition,

            // Afficher un chargement pendant la recherche GPS.
            icon: _positionEnCours
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                : const Icon(Icons.my_location),

            // Texte dynamique du bouton.
            label: Text(
              _positionEnCours
                  ? 'Recherche de la position et de la rue...'
                  : _latitude == null
                      ? 'Détecter ma position et ma rue'
                      : 'GPS : '
                          '${_latitude!.toStringAsFixed(5)}, '
                          '${_longitude!.toStringAsFixed(5)}',
            ),
          ),

          const SizedBox(height: 8),

          // Indication pour vérifier la rue.
          const Text(
            'Vérifie le nom de rue détecté. '
            'Tu peux le corriger si nécessaire.',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey,
            ),
          ),

          const SizedBox(height: 16),

          // ----------------------------------------------------
          // PHOTOS
          // ----------------------------------------------------

          Text(
            'Photos (${_photos.length}/2)',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          // Affichage des photos et du bouton d'ajout.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              // Afficher les photos déjà sélectionnées.
              for (int i = 0; i < _photos.length; i++)
                Stack(
                  children: [
                    // Aperçu de la photo.
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.memory(
                        _photos[i],
                        width: 90,
                        height: 90,
                        fit: BoxFit.cover,
                      ),
                    ),

                    // Bouton de suppression.
                    if (!_envoiEnCours && !_photoEnCours)
                      Positioned(
                        top: 0,
                        right: 0,
                        child: InkWell(
                          onTap: () => _supprimerPhoto(i),
                          child: const CircleAvatar(
                            radius: 12,
                            backgroundColor: Colors.white,
                            child: Icon(
                              Icons.close,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),

              // Afficher le bouton d'ajout
              // uniquement s'il reste une place.
              if (_photos.length < 2)
                InkWell(
                  onTap: (_envoiEnCours || _photoEnCours)
                      ? null
                      : _ajouterPhoto,
                  child: Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: fieldBorder,
                      ),
                      borderRadius: BorderRadius.circular(8),
                      color: fieldBackground,
                    ),
                    child: _photoEnCours
                        ? const Center(
                            child: SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            ),
                          )
                        : const Icon(
                            Icons.add_a_photo_outlined,
                          ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 16),

          // ----------------------------------------------------
          // DESCRIPTION
          // ----------------------------------------------------

          TextField(
            controller: _description,
            enabled: !_envoiEnCours,
            maxLines: 3,
            maxLength: 1000,
            decoration: const InputDecoration(
              labelText: 'Commentaire',
              hintText: 'Décris le problème rencontré...',
              border: OutlineInputBorder(),
            ),
          ),

          const SizedBox(height: 8),

          // ----------------------------------------------------
          // NIVEAU DE DANGER
          // ----------------------------------------------------

          const Text(
            'Niveau de danger',
            style: TextStyle(
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          // Choix du niveau de danger.
          SegmentedButton<String>(
            segments: const [
              ButtonSegment<String>(
                value: 'bas',
                label: Text('Bas'),
              ),
              ButtonSegment<String>(
                value: 'moyen',
                label: Text('Moyen'),
              ),
              ButtonSegment<String>(
                value: 'haut',
                label: Text('Haut'),
              ),
            ],

            // Niveau sélectionné.
            selected: {_danger},

            // Mettre à jour le niveau de danger.
            onSelectionChanged: _envoiEnCours
                ? null
                : (valeurs) {
                    setState(() {
                      _danger = valeurs.first;
                    });
                  },
          ),

          const SizedBox(height: 24),

          // ----------------------------------------------------
          // BOUTON D'ENVOI
          // ----------------------------------------------------

          FilledButton(
            onPressed: (_envoiEnCours || _photoEnCours)
                ? null
                : _envoyer,

            // Utiliser les couleurs de app_colors.dart.
            style: FilledButton.styleFrom(
              backgroundColor: amber,
              foregroundColor: darkBlue,
              minimumSize: const Size.fromHeight(52),
            ),

            // Afficher un indicateur pendant l'envoi.
            child: _envoiEnCours
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                    ),
                  )
                : const Text(
                    'Envoyer la réclamation',
                  ),
          ),
        ],
      ),
    );
  }
}