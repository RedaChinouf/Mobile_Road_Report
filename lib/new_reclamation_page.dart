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
  State<NewReclamationPage> createState() => _NewReclamationPageState();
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

  @override
  void dispose() {
    _rue.dispose();
    _description.dispose();
    super.dispose();
  }

  void _message(String texte) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texte)));
  }

  Future<void> _utiliserMaPosition() async {
    setState(() => _positionEnCours = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _message('Activez la localisation (GPS) du téléphone.');
        return;
      }
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _message('Permission de localisation refusée.');
        return;
      }
      final Position position = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
      });
    } catch (e) {
      _message('Position impossible : $e');
    } finally {
      if (mounted) setState(() => _positionEnCours = false);
    }
  }

  Future<void> _ajouterPhoto() async {
    if (_photos.length >= 2) return;

    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (contexte) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Prendre une photo'),
              onTap: () => Navigator.of(contexte).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choisir dans la galerie'),
              onTap: () => Navigator.of(contexte).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    try {
      final XFile? fichier = await ImagePicker().pickImage(source: source);
      if (fichier == null) return;
      final Uint8List? octets = await FlutterImageCompress.compressWithFile(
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
      setState(() => _photos.add(octets));
    } catch (e) {
      _message('Photo impossible : $e');
    }
  }

  Future<void> _envoyer() async {
    if (_categorie == null) {
      _message('Choisissez le type du problème.');
      return;
    }
    if (_rue.text.trim().length < 2) {
      _message('Indiquez le nom de la rue.');
      return;
    }
    if (_latitude == null || _longitude == null) {
      _message('Utilisez votre position GPS pour localiser la panne.');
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
      if (mounted) setState(() => _envoiEnCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Signaler un problème'),
        backgroundColor: darkBlue,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Type de problème (7 catégories)',
            style: TextStyle(fontWeight: FontWeight.bold, color: darkBlue),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in kCategories)
                ChoiceChip(
                  avatar: Icon(c.icone, size: 18),
                  label: Text(c.libelle),
                  selected: _categorie == c.code,
                  selectedColor: amber.withValues(alpha: 0.35),
                  onSelected: (_) => setState(() => _categorie = c.code),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _rue,
            decoration: InputDecoration(
              labelText: 'Nom de la rue',
              filled: true,
              fillColor: fieldBackground,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: _positionEnCours ? null : _utiliserMaPosition,
            icon: const Icon(Icons.my_location),
            label: Text(
              _latitude == null
                  ? 'Utiliser ma position GPS'
                  : 'Position : ${_latitude!.toStringAsFixed(5)}, '
                      '${_longitude!.toStringAsFixed(5)}',
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Photos (${_photos.length}/2)',
            style: const TextStyle(fontWeight: FontWeight.bold, color: darkBlue),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (int i = 0; i < _photos.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.memory(
                          _photos[i],
                          width: 90,
                          height: 90,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 2,
                        right: 2,
                        child: InkWell(
                          onTap: () => setState(() => _photos.removeAt(i)),
                          child: const CircleAvatar(
                            radius: 12,
                            backgroundColor: Colors.white,
                            child: Icon(Icons.close, size: 16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (_photos.length < 2)
                InkWell(
                  onTap: _ajouterPhoto,
                  child: Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      border: Border.all(color: fieldBorder),
                      borderRadius: BorderRadius.circular(10),
                      color: fieldBackground,
                    ),
                    child: const Icon(Icons.add_a_photo_outlined, color: darkBlue),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _description,
            maxLines: 3,
            maxLength: 1000,
            decoration: InputDecoration(
              labelText: 'Commentaire (optionnel)',
              filled: true,
              fillColor: fieldBackground,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Niveau de danger',
            style: TextStyle(fontWeight: FontWeight.bold, color: darkBlue),
          ),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment<String>(value: 'bas', label: Text('Bas')),
              ButtonSegment<String>(value: 'moyen', label: Text('Moyen')),
              ButtonSegment<String>(value: 'haut', label: Text('Haut')),
            ],
            selected: {_danger},
            onSelectionChanged: (valeurs) =>
                setState(() => _danger = valeurs.first),
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 54,
            child: ElevatedButton(
              onPressed: _envoiEnCours ? null : _envoyer,
              style: ElevatedButton.styleFrom(
                backgroundColor: amber,
                foregroundColor: darkBlue,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: _envoiEnCours
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Text(
                        'Envoyer le signalement',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}