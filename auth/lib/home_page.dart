import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_colors.dart';
import 'login_page.dart';
import 'my_reclamations_page.dart';
import 'new_reclamation_page.dart';
import 'profile_page.dart';
import 'reclamation_detail_sheet.dart';
import 'reclamation_service.dart';
import 'reclamation_ui.dart';

/// Page principale de l'application (après connexion).
/// Orchestre les 3 onglets via la barre de navigation inférieure :
/// - Onglet 0 : Carte Mapbox interactive avec recherche et marqueurs.
/// - Onglet 1 : Liste des signalements (`MyReclamationsPage`).
/// - Onglet 2 : Profil utilisateur et déconnexion (`ProfilePage`).
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  // ----------------------------------------------------------
  // 1. VARIABLES D'ÉTAT ET CONTRÔLEURS
  // ----------------------------------------------------------

  // Index de l'onglet actif dans la barre du bas (0 = Carte, 1 = Alertes, 2 = Profil).
  int _selectedIndex = 0;

  // Indicateurs de chargement pour éviter les doubles clics et afficher des spinners.
  bool _isLoggingOut = false;
  bool _isLoadingAlerts = true;

  // Détermine le rôle de l'utilisateur connecté (true = Agent/Employé, false = Citoyen).
  bool _isEmploye = false;

  // Contrôleur de la carte Mapbox et gestionnaire des marqueurs (épingles) posés dessus.
  MapboxMap? mapboxMap;
  PointAnnotationManager? _annotationManager;

  // Contrôleur du champ de recherche en haut de la carte.
  final TextEditingController _searchController = TextEditingController();

  // _allReclamations : toutes les données brutes reçues depuis Supabase.
  // _filteredReclamations : sous-liste affichée sur la carte après filtrage par recherche.
  List<Map<String, dynamic>> _allReclamations = [];
  List<Map<String, dynamic>> _filteredReclamations = [];

  // Associe l'ID technique d'un marqueur Mapbox à la liste des signalements qu'il représente.
  final Map<String, List<Map<String, dynamic>>> _groupesParMarqueur = {};

  // Compteur de sécurité pour annuler un ancien dessin de marqueurs si un nouveau démarre.
  int _renderVersion = 0;

  // ----------------------------------------------------------
  // 2. CYCLE DE VIE DU WIDGET (INIT & DISPOSE)
  // ----------------------------------------------------------

  @override
  void initState() {
    super.initState();
    // Dès l'ouverture de la page, on vérifie le rôle et on charge les signalements.
    _loadInitialData();
  }

  @override
  void dispose() {
    // Libérer la mémoire du champ de recherche quand on quitte la page.
    _searchController.dispose();
    super.dispose();
  }

  // ----------------------------------------------------------
  // 3. CHARGEMENT DES DONNÉES ET DÉCONNEXION (SUPABASE)
  // ----------------------------------------------------------

  /// Vérifie si l'utilisateur est un employé puis récupère les signalements adaptés :
  /// - Employé : voit tous les signalements non refusés.
  /// - Citoyen : voit uniquement ses propres signalements.
  Future<void> _loadInitialData() async {
    setState(() => _isLoadingAlerts = true);
    try {
      final bool isEmp = await ReclamationService.estEmploye();
      final List<Map<String, dynamic>> records = isEmp
          ? await ReclamationService.lireReclamationsCarteEmploye()
          : await ReclamationService.lireMesReclamations();

      if (!mounted) return;
      setState(() {
        _isEmploye = isEmp;
        _allReclamations = records;
        _filteredReclamations = records;
        _isLoadingAlerts = false;
      });

      // Dessiner les marqueurs sur la carte et centrer la caméra sur le premier.
      await _renderMarkers(flyToFirst: true);
    } catch (e) {
      debugPrint('Supabase load error: $e');
      if (!mounted) return;
      setState(() => _isLoadingAlerts = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur de chargement des signalements : $e')),
      );
    }
  }

  /// Déconnecte l'utilisateur de Supabase, désactive "Se souvenir de moi"
  /// et vide l'historique de navigation pour revenir à l'écran de connexion.
  Future<void> logout() async {
    if (_isLoggingOut) return;
    setState(() => _isLoggingOut = true);

    try {
      await ReclamationService.deconnecter();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('rememberMe', false);

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginPage()),
        (route) => false, // Supprime toutes les pages précédentes de la pile.
      );
    } catch (e) {
      debugPrint('Logout error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Échec de la déconnexion : $e')));
    } finally {
      if (mounted) {
        setState(() => _isLoggingOut = false);
      }
    }
  }

  // ----------------------------------------------------------
  // 4. CONFIGURATION DE LA CARTE MAPBOX ET FENÊTRE RÉSUMÉ
  // ----------------------------------------------------------

  /// Appelée automatiquement dès que la carte Mapbox est prête à l'affichage.
  Future<void> _onMapCreated(MapboxMap controller) async {
    mapboxMap = controller;

    try {
      // Masquer l'échelle en haut de la carte pour éviter qu'elle chevauche la barre de recherche.
      await mapboxMap?.scaleBar.updateSettings(
        ScaleBarSettings(enabled: false),
      );

      // Créer le gestionnaire d'annotations (épingles) et écouter les clics dessus.
      _annotationManager = await controller.annotations
          .createPointAnnotationManager();

      _annotationManager!.tapEvents(
        onTap: (PointAnnotation annotation) {
          final groupe = _groupesParMarqueur[annotation.id];
          if (groupe != null && mounted) {
            _openMarkerWindow(groupe);
          }
        },
      );

      await _renderMarkers(flyToFirst: true);
    } catch (e) {
      debugPrint('Mapbox setup error: $e');
    }
  }

  /// Ouvre la fenêtre résumé (`reclamation_detail_sheet.dart`) pour un signalement
  /// ou un groupe de signalements proches, et recharge la carte si un statut a changé.
  Future<void> _openMarkerWindow(List<Map<String, dynamic>> groupe) async {
    final bool? updated = await ouvrirFenetreResumeReclamation(
      context: context,
      groupe: groupe,
      isEmploye: _isEmploye,
    );

    if (updated == true) {
      await _loadInitialData();
    }
  }

  // ----------------------------------------------------------
  // 5. DESSIN DES MARQUEURS, RECHERCHE ET ANIMATIONS CAMÉRA
  // ----------------------------------------------------------

  /// Efface les anciens marqueurs et place les nouveaux sur la carte Mapbox.
  /// Pour les employés, regroupe automatiquement les signalements proches de même catégorie.
  Future<void> _renderMarkers({bool flyToFirst = false}) async {
    final manager = _annotationManager;
    if (manager == null) return;

    final int version = ++_renderVersion;
    await manager.deleteAll();
    _groupesParMarqueur.clear();

    final List<List<Map<String, dynamic>>> groupes = _isEmploye
        ? grouperReclamations(_filteredReclamations)
        : _filteredReclamations.map((r) => [r]).toList();

    for (final groupe in groupes) {
      final premier = groupe.first;
      final double lat = (premier['latitude'] as num).toDouble();
      final double lng = (premier['longitude'] as num).toDouble();
      final String catCode = (premier['categorie'] as String?) ?? 'autre';
      final String statut = (premier['statut'] as String?) ?? 'inprogress';

      // Générer (ou récupérer du cache) l'image PNG de l'épingle colorée.
      final Uint8List pinPng = await _MarkerIconCache.getPinBytes(
        categorieCode: catCode,
        statut: statut,
        count: groupe.length > 1 ? groupe.length : null,
      );

      // Si une autre mise à jour a été lancée entre-temps, on abandonne celle-ci.
      if (version != _renderVersion) return;

      final annotation = await manager.create(
        PointAnnotationOptions(
          geometry: Point(coordinates: Position(lng, lat)),
          image: pinPng,
          iconSize: 0.90,
          iconAnchor:
              IconAnchor.BOTTOM, // La pointe touche exactement le point GPS.
        ),
      );
      _groupesParMarqueur[annotation.id] = groupe;
    }

    // Centrer sur le signalement non résolu le plus ancien si demandé.
    if (flyToFirst && groupes.isNotEmpty && version == _renderVersion) {
      final candidates = _filteredReclamations
          .where((r) => r['statut'] != ReclamationService.statutResolu)
          .toList();

      candidates.sort((a, b) {
        final dateA = DateTime.tryParse(
          a['date_reclamation']?.toString() ?? '',
        );
        final dateB = DateTime.tryParse(
          b['date_reclamation']?.toString() ?? '',
        );

        if (dateA == null) return dateB == null ? 0 : 1;
        if (dateB == null) return -1;
        return dateA.compareTo(dateB);
      });

      if (candidates.isNotEmpty) {
        final cible = candidates.first;
        await _flyToLocation(
          (cible['latitude'] as num).toDouble(),
          (cible['longitude'] as num).toDouble(),
          zoom: 15.0,
        );
      }
    }
  }

  /// Déplace la caméra de la carte avec une animation fluide vers une position GPS.
  Future<void> _flyToLocation(
    double lat,
    double lng, {
    double zoom = 15.0,
  }) async {
    await mapboxMap?.flyTo(
      CameraOptions(
        center: Point(coordinates: Position(lng, lat)),
        zoom: zoom,
      ),
      MapAnimationOptions(duration: 850),
    );
  }

  /// Filtre en temps réel les signalements selon le texte saisi (rue, catégorie ou statut)
  /// et redessine les marqueurs correspondants sur la carte.
  void _onSearchSubmitted(String query) {
    final trimmed = query.trim().toLowerCase();
    setState(() {
      if (trimmed.isEmpty) {
        _filteredReclamations = _allReclamations;
      } else {
        _filteredReclamations = _allReclamations.where((r) {
          final rue = (r['route_name'] ?? '').toString().toLowerCase();
          final cat = categorieParCode(r['categorie']).libelle.toLowerCase();
          final stat = libelleStatut(r['statut'] as String?).toLowerCase();
          return rue.contains(trimmed) ||
              cat.contains(trimmed) ||
              stat.contains(trimmed);
        }).toList();
      }
    });

    _renderMarkers(flyToFirst: true);
  }

  /// Ouvre le formulaire de création d'une réclamation et recharge la carte au retour.
  Future<void> _openCreateAlert() async {
    final bool? created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (pageContext) => NewReclamationPage(
          onCreated: () => Navigator.of(pageContext).pop(true),
        ),
      ),
    );
    if (created == true) {
      await _loadInitialData();
    }
  }

  // ----------------------------------------------------------
  // 6. CONSTRUCTION DE L'INTERFACE PRINCIPALE (3 ONGLETS)
  // ----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      // ---------------- ONGLET 0 : CARTE PLEIN ÉCRAN ----------------
      Stack(
        children: [
          // Fond : Carte Mapbox centrée par défaut sur Oujda.
          MapWidget(
            key: const ValueKey("mapwidget"),
            viewport: CameraViewportState(
              center: Point(
                coordinates: Position(
                  -1.898986, // Longitude Oujda
                  34.655947694377964, // Latitude Oujda
                ),
              ),
              zoom: 12.0,
            ),
            onMapCreated: _onMapCreated,
          ),

          // Haut : Barre de recherche vitrée + légende des couleurs de statut.
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildGlassSearchBar(),
                  const SizedBox(height: 10),
                  _buildStatusLegendPill(),
                ],
              ),
            ),
          ),

          // Bas droite : Bouton actualiser + bouton "+" (uniquement pour les citoyens).
          Positioned(
            right: 24,
            bottom: 112,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FloatingActionButton.small(
                  heroTag: 'refresh_markers',
                  backgroundColor: Colors.white.withValues(alpha: 0.92),
                  foregroundColor: darkBlue,
                  onPressed: _isLoadingAlerts ? null : _loadInitialData,
                  child: _isLoadingAlerts
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded),
                ),
                if (!_isEmploye) ...[
                  const SizedBox(height: 10),
                  FloatingActionButton(
                    heroTag: 'add_alert',
                    backgroundColor: amber,
                    foregroundColor: darkBlue,
                    onPressed: _openCreateAlert,
                    child: const Icon(Icons.add_rounded, size: 28),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),

      // ---------------- ONGLET 1 : LISTE DES SIGNALEMENTS ----------------
      MyReclamationsPage(
        isEmploye: _isEmploye,
        isLoading: _isLoadingAlerts,
        reclamations: _allReclamations,
        onRefresh: _loadInitialData,
        onSelectReclamation: (item) async {
          final latitude = item['latitude'];
          final longitude = item['longitude'];
          if (latitude is num && longitude is num) {
            setState(() => _selectedIndex = 0);
            await _flyToLocation(latitude.toDouble(), longitude.toDouble());
            if (mounted) {
              _openMarkerWindow([item]);
            }
          }
        },
      ),

      // ---------------- ONGLET 2 : PROFIL UTILISATEUR ----------------
      ProfilePage(
        isEmploye: _isEmploye,
        isLoggingOut: _isLoggingOut,
        reclamations: _allReclamations,
        onLogout: logout,
      ),
    ];

    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: true,
      resizeToAvoidBottomInset: false,
      // IndexedStack garde les 3 onglets en mémoire sans recharger la carte à chaque changement.
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: _buildGlassNavBar(),
    );
  }

  // ----------------------------------------------------------
  // 7. COMPOSANTS VISUELS (LÉGENDE, BARRE DE RECHERCHE, NAVIGATION)
  // ----------------------------------------------------------

  /// Pilule blanche affichant la signification des 3 couleurs de marqueurs.
  Widget _buildStatusLegendPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _LegendDot(color: statusNotApprovedRed, label: 'Refusée'),
          SizedBox(width: 12),
          _LegendDot(color: statusInProgressAmber, label: 'En cours'),
          SizedBox(width: 12),
          _LegendDot(color: statusFinishedGreen, label: 'Terminée'),
        ],
      ),
    );
  }

  /// Barre de recherche flottante avec effet de flou ("Glassmorphism").
  Widget _buildGlassSearchBar() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(38),
        boxShadow: const [
          BoxShadow(
            color: Color.fromARGB(70, 255, 210, 84),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(38),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(38),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.75),
                  const Color.fromARGB(40, 255, 210, 84),
                ],
              ),
              border: Border.all(
                color: Colors.black.withValues(alpha: 0.12),
                width: 1.2,
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.search_rounded,
                  color: Color(0xFF1A1D26),
                  size: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onSubmitted: (q) {
                      FocusScope.of(context).unfocus();
                      _onSearchSubmitted(q);
                    },
                    onChanged: _onSearchSubmitted,
                    textInputAction: TextInputAction.search,
                    style: const TextStyle(
                      color: Color(0xFF1A1D26),
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Rechercher une rue, catégorie ou statut...',
                      hintStyle: TextStyle(
                        color: Colors.black.withValues(alpha: 0.45),
                        fontSize: 15,
                        fontWeight: FontWeight.w400,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  ),
                ),
                // Bouton croix "X" pour effacer la recherche dès que du texte est saisi.
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _searchController,
                  builder: (context, value, child) {
                    if (value.text.isEmpty) return const SizedBox.shrink();
                    return GestureDetector(
                      onTap: () {
                        _searchController.clear();
                        _onSearchSubmitted('');
                      },
                      child: Icon(
                        Icons.close_rounded,
                        color: Colors.black.withValues(alpha: 0.55),
                        size: 20,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Barre de navigation inférieure flottante avec effet verre dépoli.
  Widget _buildGlassNavBar() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(38),
            boxShadow: const [
              BoxShadow(
                color: Color.fromARGB(70, 255, 210, 84),
                blurRadius: 20,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(38),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                height: 72,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(38),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withValues(alpha: 0.75),
                      const Color.fromARGB(40, 255, 210, 84),
                    ],
                  ),
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.12),
                    width: 1.2,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildNavItem(
                      index: 0,
                      icon: Icons.map_outlined,
                      selectedIcon: Icons.map_rounded,
                      label: 'Carte',
                    ),
                    _buildNavItem(
                      index: 1,
                      icon: Icons.warning_amber_rounded,
                      selectedIcon: Icons.warning_rounded,
                      label: 'Alertes',
                    ),
                    _buildNavItem(
                      index: 2,
                      icon: Icons.person_outline_rounded,
                      selectedIcon: Icons.person_rounded,
                      label: 'Profil',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Élément individuel (icône + libellé + point indicateur) de la barre de navigation.
  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required IconData selectedIcon,
    required String label,
  }) {
    final bool isSelected = _selectedIndex == index;
    const Color activeColor = Color(0xFF1A1D26);
    final Color inactiveColor = Colors.black.withValues(alpha: 0.50);

    return GestureDetector(
      onTap: () {
        if (_selectedIndex == index) return;
        setState(() {
          _selectedIndex = index;
        });
      },
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 75,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: isSelected ? 1.1 : 1.0,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutBack,
              child: Icon(
                isSelected ? selectedIcon : icon,
                color: isSelected ? activeColor : inactiveColor,
                size: 26,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? activeColor : inactiveColor,
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: isSelected ? 5 : 0,
              height: isSelected ? 5 : 0,
              decoration: const BoxDecoration(
                color: activeColor,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Petit point coloré + texte utilisé dans la légende en haut de la carte.
class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: darkBlue,
          ),
        ),
      ],
    );
  }
}

/// Dessine dynamiquement les épingles (pins) personnalisées sur un Canvas
/// et les garde en cache mémoire pour éviter de les redessiner à chaque mouvement.
class _MarkerIconCache {
  static final Map<String, Uint8List> _cache = {};

  /// Retourne les octets PNG de l'épingle (depuis le cache si déjà générée).
  static Future<Uint8List> getPinBytes({
    required String categorieCode,
    required String statut,
    int? count,
  }) async {
    final String key = '${categorieCode}_${statut}_${count ?? 1}';
    final cached = _cache[key];
    if (cached != null) return cached;

    final cat = categorieParCode(categorieCode);
    final Color pinColor = couleurStatut(statut);
    final bytes = await _drawPinPng(cat.icone, pinColor, count: count);
    _cache[key] = bytes;
    return bytes;
  }

  /// Dessine l'ombre, la pointe, le cercle coloré, l'icône et le badge compteur éventuel.
  static Future<Uint8List> _drawPinPng(
    IconData iconData,
    Color pinColor, {
    int? count,
  }) async {
    const double width = 124;
    const double height = 144;
    const double circleRadius = 48;
    const Offset circleCenter = Offset(width / 2, 54);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // 1. Ombre portée au sol sous la pointe.
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(width / 2, 136),
        width: 34,
        height: 10,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.25),
    );

    // 2. Triangle blanc formant la pointe inférieure de l'épingle.
    final Path pointer = Path()
      ..moveTo(width / 2 - 20, 86)
      ..lineTo(width / 2, 136)
      ..lineTo(width / 2 + 20, 86)
      ..close();
    canvas.drawPath(pointer, Paint()..color = Colors.white);

    // 3. Cercle extérieur blanc + cercle intérieur de la couleur du statut.
    canvas.drawCircle(
      circleCenter,
      circleRadius,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      circleCenter,
      circleRadius - 6,
      Paint()..color = pinColor,
    );

    // 4. Icône de la catégorie centrée dans le cercle.
    final iconPainter = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: String.fromCharCode(iconData.codePoint),
        style: TextStyle(
          fontSize: 48,
          fontFamily: iconData.fontFamily,
          package: iconData.fontPackage,
          color: Colors.white,
        ),
      ),
    )..layout();
    iconPainter.paint(
      canvas,
      Offset(
        circleCenter.dx - iconPainter.width / 2,
        circleCenter.dy - iconPainter.height / 2,
      ),
    );

    // 5. Badge compteur en haut à droite si plusieurs signalements sont regroupés.
    if (count != null && count > 1) {
      const Offset badgeCenter = Offset(width - 22, 22);
      canvas.drawCircle(badgeCenter, 20, Paint()..color = Colors.white);
      canvas.drawCircle(badgeCenter, 17, Paint()..color = darkBlue);

      final countPainter = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: '$count',
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      )..layout();
      countPainter.paint(
        canvas,
        Offset(
          badgeCenter.dx - countPainter.width / 2,
          badgeCenter.dy - countPainter.height / 2,
        ),
      );
    }

    // Convertir le dessin Canvas en image PNG binaire (Uint8List).
    final picture = recorder.endRecording();
    final ui.Image img = await picture.toImage(width.toInt(), height.toInt());
    final ByteData? byteData = await img.toByteData(
      format: ui.ImageByteFormat.png,
    );
    return byteData!.buffer.asUint8List();
  }
}

/// Regroupe les réclamations proches de même catégorie pour éviter les marqueurs superposés.
List<List<Map<String, dynamic>>> grouperReclamations(
  List<Map<String, dynamic>> reclamations,
) {
  final groupes = <String, List<Map<String, dynamic>>>{};
  for (final reclamation in reclamations) {
    final latitude = reclamation['latitude'];
    final longitude = reclamation['longitude'];
    if (latitude is! num || longitude is! num) continue;

    final categorie = reclamation['categorie'] ?? 'autre';
    // Multiplier par 20000 donne une grille d'environ 5 mètres (1 degré ≈ 111 km -> 111000 / 20000 ≈ 5.5 m).
    // On inclut $categorie dans la clé pour ne regrouper QUE les pannes du même type.
    final cle =
        '$categorie:{(latitude * 20000).round()}:${(longitude * 20000).round()}:$categorie';
    (groupes[cle] ??= []).add(reclamation);
  }
  return groupes.values.toList();
}
