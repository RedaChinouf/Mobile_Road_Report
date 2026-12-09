import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import 'app_colors.dart';
import 'reclamation_service.dart';
import 'reclamation_ui.dart';

class NewReclamationPage extends StatefulWidget {
  const NewReclamationPage({super.key});

  @override
  State<NewReclamationPage> createState() =>
      _NewReclamationPageState();
}

class _NewReclamationPageState extends State<NewReclamationPage> {
  final TextEditingController _rue = TextEditingController();
  final TextEditingController _description = TextEditingController();

  String? _categorie;
  String _danger = 'moyen';

  double? _latitude;
  double? _longitude;

  final List<Uint8List> _photos = [];

  bool _positionEnCours = false;
  bool _envoiEnCours = false;

  // --------------------------------------------------
  // DISPOSE
  // --------------------------------------------------

  @override
  void dispose() {
    _rue.dispose();
    _description.dispose();
    super.dispose();
  }

  // --------------------------------------------------
  // MESSAGE
  // --------------------------------------------------

  void _message(String texte) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(texte),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // GPS LOCATION
  // --------------------------------------------------

  Future<void> _utiliserMaPosition() async {
    if (_positionEnCours) return;

    setState(() => _positionEnCours = true);

    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _message('Activez la localisation (GPS) du téléphone.');
        return;
      }

      LocationPermission permission =
          await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _message('Permission de localisation refusée.');
        return;
      }

      final Position position =
          await Geolocator.getCurrentPosition();

      if (!mounted) return;

      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
      });

      _message('Position GPS récupérée avec succès.');
    } catch (e) {
      _message('Position impossible : $e');
    } finally {
      if (mounted) {
        setState(() => _positionEnCours = false);
      }
    }
  }

  // --------------------------------------------------
  // ADD PHOTO
  // --------------------------------------------------

  Future<void> _ajouterPhoto() async {
    if (_photos.length >= 2) return;

    final ImageSource? source =
        await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(22),
        ),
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
              leading: const Icon(
                Icons.photo_camera,
                color: darkBlue,
              ),
              title: const Text('Prendre une photo'),
              onTap: () {
                Navigator.of(contexte).pop(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.photo_library,
                color: darkBlue,
              ),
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

    if (!mounted || source == null) return;

    try {
      final XFile? fichier =
          await ImagePicker().pickImage(source: source);

      if (fichier == null || !mounted) return;

      if (_photos.length >= 2) return;

      final Uint8List? octets =
          await FlutterImageCompress.compressWithFile(
        fichier.path,
        minWidth: 1280,
        minHeight: 1280,
        quality: 70,
        format: CompressFormat.jpeg,
      );

      if (octets == null) {
        _message('Photo illisible.');
        return;
      }

      if (!mounted) return;

      setState(() {
        _photos.add(octets);
      });
    } catch (e) {
      _message('Photo impossible : $e');
    }
  }

  // --------------------------------------------------
  // REMOVE PHOTO
  // --------------------------------------------------

  void _supprimerPhoto(int index) {
    if (index < 0 || index >= _photos.length) return;

    setState(() {
      _photos.removeAt(index);
    });
  }

  // --------------------------------------------------
  // SEND RECLAMATION
  // --------------------------------------------------

  Future<void> _envoyer() async {
    if (_envoiEnCours) return;

    if (_categorie == null) {
      _message('Choisissez le type du problème.');
      return;
    }

    if (_rue.text.trim().length < 2) {
      _message('Indiquez le nom de la rue.');
      return;
    }

    if (_latitude == null || _longitude == null) {
      _message(
        'Utilisez votre position GPS pour localiser la panne.',
      );
      return;
    }

    setState(() => _envoiEnCours = true);

    try {
      await ReclamationService.creerReclamation(
        longitude: _longitude!,
        latitude: _latitude!,
        routeName: _rue.text.trim(),
        categorie: _categorie!,
        photos: _photos,
        description: _description.text.trim(),
        dangerLevel: _danger,
      );

      if (!mounted) return;

      _message('Signalement envoyé ✅');

      Navigator.of(context).pop(true);
    } catch (e) {
      _message('Envoi impossible : $e');
    } finally {
      if (mounted) {
        setState(() => _envoiEnCours = false);
      }
    }
  }

  // --------------------------------------------------
  // SECTION TITLE
  // --------------------------------------------------

  Widget _buildSectionTitle(
    String title,
    String subtitle,
    IconData icon,
  ) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: amber.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(
            icon,
            color: darkBlue,
            size: 21,
          ),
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
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.blueGrey,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // CARD DECORATION
  // --------------------------------------------------

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: const Color(0xFFE8EDF5),
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.025),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // INPUT DECORATION
  // --------------------------------------------------

  InputDecoration _inputDecoration(
    String hint,
    IconData icon,
  ) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(
        icon,
        color: Colors.blueGrey,
        size: 21,
      ),
      filled: true,
      fillColor: const Color(0xFFF7F9FC),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(
          color: Color(0xFFE8EDF5),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(
          color: darkBlue,
          width: 1.5,
        ),
      ),
      contentPadding: const EdgeInsets.all(16),
    );
  }

  // --------------------------------------------------
  // BUILD UI
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),

      // APP BAR
      appBar: AppBar(
        elevation: 0,
        backgroundColor: darkBlue,
        foregroundColor: Colors.white,
        centerTitle: false,
        title: const Text(
          'Nouveau signalement',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 19,
          ),
        ),
      ),

      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [

          // HEADER
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  darkBlue,
                  darkBlue.withValues(alpha: 0.85),
                ],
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

          // CATEGORY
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
                    onSelected: (_) {
                      setState(() => _categorie = c.code);
                    },
                  ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // LOCATION
          _buildSectionTitle(
            'Localisation',
            'Indiquez où se trouve le problème',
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
                  decoration: _inputDecoration(
                    'Nom de la rue',
                    Icons.signpost_outlined,
                  ),
                ),

                const SizedBox(height: 14),

                InkWell(
                  onTap: _positionEnCours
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
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(
                                _latitude == null
                                    ? 'Position GPS'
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
                                    ? 'Appuyez pour détecter votre position'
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

          // PHOTOS
          _buildSectionTitle(
            'Photos',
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
                    onTap: _ajouterPhoto,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: 105,
                      height: 105,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF4F7FC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: fieldBorder,
                        ),
                      ),
                      child: const Column(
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

          // DESCRIPTION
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
                  borderSide: const BorderSide(
                    color: Color(0xFFE8EDF5),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(13),
                  borderSide: const BorderSide(
                    color: darkBlue,
                    width: 1.5,
                  ),
                ),
                contentPadding: const EdgeInsets.all(16),
              ),
            ),
          ),

          const SizedBox(height: 24),

          // DANGER LEVEL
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
              onSelectionChanged: (valeurs) {
                setState(() => _danger = valeurs.first);
              },
            ),
          ),

          const SizedBox(height: 30),

          // SUBMIT BUTTON
          SizedBox(
            height: 58,
            child: ElevatedButton(
              onPressed: _envoiEnCours ? null : _envoyer,
              style: ElevatedButton.styleFrom(
                backgroundColor: amber,
                foregroundColor: darkBlue,
                disabledBackgroundColor:
                    amber.withValues(alpha: 0.5),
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
                    : const Row(
                        key: ValueKey('send'),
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

          const SizedBox(height: 20),
        ],
      ),
    );
  }
}