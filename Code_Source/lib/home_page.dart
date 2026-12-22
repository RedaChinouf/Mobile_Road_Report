import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart' as geo;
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
import 'reclamation_utils.dart';

/// Conserve la carte, les signalements et le profil dans trois onglets.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _selectedIndex = 0;
  bool _isLoggingOut = false;
  bool _isLoadingAlerts = true;
  bool _isEmploye = false;
  bool _roleConnu = false;
  bool _demandeSuivi = false;
  bool _ficheOuverte = false;
  Cancelable? _ecouteMarqueurs;
  Future<void> _rendu = Future<void>.value();
  bool _isLocating = false;
  bool _isFollowingLocation = false;
  double? _locationAccuracyMeters;
  StreamSubscription<geo.Position>? _positionSubscription;

  MapboxMap? mapboxMap;
  PointAnnotationManager? _annotationManager;
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _allReclamations = [];
  List<Map<String, dynamic>> _filteredReclamations = [];
  Map<String, dynamic>? _clientProfile;

  final Map<String, List<Map<String, dynamic>>> _groupesParMarqueur = {};
  int _renderVersion = 0;
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _ecouteMarqueurs?.cancel();
    _positionSubscription?.cancel();
    _renderVersion++;
    mapboxMap = null;
    _annotationManager = null;
    _searchController.dispose();
    super.dispose();
  }

  // Une seule lecture alimente la carte, la liste filtrable et les statistiques.
  Future<void> _loadInitialData() async {
    if (!mounted) return;
    setState(() => _isLoadingAlerts = true);
    try {
      final bool isEmp = await ReclamationService.estEmploye();
      final List<Map<String, dynamic>> records = isEmp
          ? await ReclamationService.lireToutesReclamations()
          : await ReclamationService.lireMesReclamations();
      Map<String, dynamic>? profile;
      if (!isEmp) {
        // L’absence du profil ne doit pas empêcher l’ouverture de la carte.
        try {
          profile = await ReclamationService.lireProfilClient();
        } catch (e) {
          profile = _clientProfile;
          debugPrint('Lecture du profil impossible : $e');
        }
      }

      if (!mounted) return;
      setState(() {
        _isEmploye = isEmp;
        _roleConnu = true;
        _allReclamations = records;
        _filteredReclamations = filtrerCarte(
          records,
          _searchController.text,
          employe: isEmp,
        );
        _clientProfile = profile;
        _isLoadingAlerts = false;
      });
      await _renderMarkers(flyToFirst: true);
    } catch (e) {
      debugPrint('Erreur de chargement Supabase : $e');
      if (!mounted) return;
      setState(() => _isLoadingAlerts = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur de chargement des signalements : $e')),
      );
    }
  }

  // Effacer aussi le choix de mémorisation pour le prochain démarrage.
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
        (route) => false,
      );
    } catch (e) {
      debugPrint('Erreur de déconnexion : $e');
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

  Future<void> _onMapCreated(MapboxMap controller) async {
    _ecouteMarqueurs?.cancel();
    _renderVersion++;
    _annotationManager = null;
    mapboxMap = controller;

    try {
      await mapboxMap?.scaleBar.updateSettings(
        ScaleBarSettings(enabled: false),
      );

      final manager = await controller.annotations
          .createPointAnnotationManager();
      if (!mounted || mapboxMap != controller) return;
      _annotationManager = manager;

      // Conserver le lien entre l’identifiant Mapbox et les fiches à ouvrir.
      _ecouteMarqueurs = manager.tapEvents(
        onTap: (PointAnnotation annotation) {
          final groupe = _groupesParMarqueur[annotation.id];
          if (groupe != null && mounted) {
            _openMarkerWindow(groupe);
          }
        },
      );

      await _renderMarkers(flyToFirst: true);
    } catch (e) {
      debugPrint('Initialisation de Mapbox impossible : $e');
    }
  }

  Future<void> _openMarkerWindow(List<Map<String, dynamic>> groupe) async {
    if (_ficheOuverte || !mounted || groupe.isEmpty) return;
    _ficheOuverte = true;
    try {
      final updated = await afficherResumeReclamations(
        context,
        groupe,
        modeEmploye: _isEmploye,
      );
      if (updated == true && mounted) await _loadInitialData();
    } finally {
      _ficheOuverte = false;
    }
  }

  /// Sérialiser les effacements et les créations pour empêcher un ancien
  /// résultat de recherche de déposer un repère après le suivant.
  Future<void> _renderMarkers({bool flyToFirst = false}) {
    final version = ++_renderVersion;
    _rendu = _rendu.then((_) async {
      if (!mounted || version != _renderVersion) return;
      try {
        await _dessinerMarqueurs(version, flyToFirst);
      } catch (e) {
        debugPrint('Affichage des repères impossible : $e');
      }
    });
    return _rendu;
  }

  Future<void> _dessinerMarqueurs(int version, bool flyToFirst) async {
    final manager = _annotationManager;
    if (manager == null) return;

    await manager.deleteAll();
    if (!mounted || version != _renderVersion) return;
    _groupesParMarqueur.clear();

    final List<List<Map<String, dynamic>>> groupes = _isEmploye
        ? grouperReclamations(_filteredReclamations)
        : _filteredReclamations.where(positionValide).map((r) => [r]).toList();

    for (var index = 0; index < groupes.length; index++) {
      if (!mounted || version != _renderVersion) return;
      final groupe = groupes[index];
      if (groupe.isEmpty) continue;
      final premier = groupe.first;
      final lat = lireNombre(premier['latitude'])!;
      final lng = lireNombre(premier['longitude'])!;
      final catCode = premier['categorie']?.toString() ?? 'autre';
      final statut = premier['statut']?.toString() ?? 'inprogress';

      final Uint8List pinPng = await _MarkerIconCache.getPinBytes(
        categorieCode: catCode,
        statut: statut,
        count: groupe.length > 1 ? groupe.length : null,
      );

      if (version != _renderVersion) return;

      final annotation = await manager.create(
        PointAnnotationOptions(
          geometry: Point(coordinates: Position(lng, lat)),
          image: pinPng,
          iconSize: 0.68,
          iconAnchor: IconAnchor.BOTTOM,
        ),
      );
      if (!mounted || version != _renderVersion) return;
      _groupesParMarqueur[annotation.id] = groupe;

      // Laisse Flutter afficher les images pendant l'ajout de grandes séries.
      if (index > 0 && index % 20 == 0) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    if (flyToFirst && !_isFollowingLocation && version == _renderVersion) {
      final cible = cibleCarte(_filteredReclamations);
      if (cible == null) return;
      await _flyToLocation(
        lireNombre(cible['latitude'])!,
        lireNombre(cible['longitude'])!,
        zoom: cible['statut'] == ReclamationService.statutResolu ? 13.5 : 15,
      );
    }
  }

  /// Localisation ponctuelle avec cercle de précision sur la carte.
  Future<void> _locateMe() async {
    if (_isLocating) return;

    final map = mapboxMap;
    if (map == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('La carte est encore en cours de chargement.'),
        ),
      );
      return;
    }

    setState(() => _isLocating = true);

    try {
      if (!await _ensureLocationPermission() || !mounted) return;

      final position = await geo.Geolocator.getCurrentPosition(
        locationSettings: const geo.LocationSettings(
          accuracy: geo.LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );

      if (!mounted || mapboxMap != map) return;
      setState(() => _locationAccuracyMeters = position.accuracy);

      // Affiche le point bleu de position actuelle sur la carte Mapbox.
      await map.location.updateSettings(
        LocationComponentSettings(
          enabled: true,
          pulsingEnabled: true,
          showAccuracyRing: true,
        ),
      );

      await _flyToLocation(position.latitude, position.longitude, zoom: 16.0);
    } on TimeoutException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'La localisation prend trop de temps. Vérifiez le GPS et réessayez.',
          ),
        ),
      );
    } catch (e, stackTrace) {
      debugPrint('Erreur de localisation : $e');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Impossible de récupérer votre position. Réessayez.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLocating = false);
      }
    }
  }

  Future<bool> _ensureLocationPermission() async {
    if (!await geo.Geolocator.isLocationServiceEnabled()) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Activez le GPS pour utiliser cette fonction.'),
          action: SnackBarAction(
            label: 'Paramètres',
            onPressed: () => geo.Geolocator.openLocationSettings(),
          ),
        ),
      );
      return false;
    }

    var permission = await geo.Geolocator.checkPermission();
    if (permission == geo.LocationPermission.denied) {
      permission = await geo.Geolocator.requestPermission();
    }
    final granted =
        permission == geo.LocationPermission.whileInUse ||
        permission == geo.LocationPermission.always;
    if (!granted && mounted) {
      final permanentlyDenied =
          permission == geo.LocationPermission.deniedForever;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            permanentlyDenied
                ? 'Autorisez la localisation dans les paramètres de l’application.'
                : 'L’autorisation de localisation est nécessaire.',
          ),
          action: permanentlyDenied
              ? SnackBarAction(
                  label: 'Paramètres',
                  onPressed: () => geo.Geolocator.openAppSettings(),
                )
              : null,
        ),
      );
    }
    return granted;
  }

  /// Le suivi GPS recentre la carte à chaque déplacement de dix mètres.
  Future<void> _toggleFollowLocation() async {
    if (_demandeSuivi || _isLocating) return;
    if (_isFollowingLocation) {
      setState(() => _isFollowingLocation = false);
      final abonnement = _positionSubscription;
      _positionSubscription = null;
      await abonnement?.cancel();
      return;
    }
    final map = mapboxMap;
    if (map == null) return;
    setState(() => _demandeSuivi = true);
    try {
      if (!await _ensureLocationPermission() || !mounted || mapboxMap != map) {
        return;
      }
      await map.location.updateSettings(
        LocationComponentSettings(
          enabled: true,
          pulsingEnabled: true,
          showAccuracyRing: true,
        ),
      );
      if (!mounted || mapboxMap != map) return;
      setState(() => _isFollowingLocation = true);
      const settings = geo.LocationSettings(
        accuracy: geo.LocationAccuracy.high,
        distanceFilter: 10,
      );
      _positionSubscription =
          geo.Geolocator.getPositionStream(locationSettings: settings).listen(
            (position) async {
              if (!mounted || !_isFollowingLocation) return;
              setState(() => _locationAccuracyMeters = position.accuracy);
              try {
                await _flyToLocation(
                  position.latitude,
                  position.longitude,
                  zoom: 16,
                  durationMs: 350,
                );
              } catch (e) {
                debugPrint('Erreur de suivi sur la carte : $e');
              }
            },
            cancelOnError: true,
            onError: _erreurSuivi,
            onDone: () {
              if (mounted) setState(() => _isFollowingLocation = false);
            },
          );
    } catch (e) {
      _erreurSuivi(e);
    } finally {
      if (mounted) setState(() => _demandeSuivi = false);
    }
  }

  void _erreurSuivi(Object erreur) {
    debugPrint('Erreur du suivi GPS : $erreur');
    if (!mounted) return;
    setState(() => _isFollowingLocation = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Suivi GPS interrompu.')));
  }

  Future<void> _flyToLocation(
    double lat,
    double lng, {
    double zoom = 15.0,
    int durationMs = 850,
  }) async {
    await mapboxMap?.flyTo(
      CameraOptions(
        center: Point(coordinates: Position(lng, lat)),
        zoom: zoom,
      ),
      MapAnimationOptions(duration: durationMs),
    );
  }

  // Filtrer après une courte pause. Seule la validation au clavier
  // déclenche un recentrage, pour ne pas animer la carte à chaque touche.
  void _onSearchSubmitted(String query, {bool centrer = false}) {
    _searchDebounce?.cancel();
    void appliquer() {
      if (!mounted) return;
      _filteredReclamations = filtrerCarte(
        _allReclamations,
        query,
        employe: _isEmploye,
      );
      _renderMarkers(flyToFirst: centrer);
    }

    if (centrer) {
      appliquer();
    } else {
      _searchDebounce = Timer(const Duration(milliseconds: 300), appliquer);
    }
  }

  /// L’ouverture depuis la liste vise une fiche précise, même si son
  /// repère est habituellement regroupé ou si une recherche la masquait.
  Future<void> _ouvrirDepuisListe(Map<String, dynamic> item) async {
    if (positionValide(item)) {
      _searchDebounce?.cancel();
      final refuse =
          _isEmploye && item['statut'] == ReclamationService.statutRefuse;
      _searchController.text = refuse
          ? libelleCourtStatut(ReclamationService.statutRefuse)
          : '';
      _filteredReclamations = filtrerCarte(
        _allReclamations,
        _searchController.text,
        employe: _isEmploye,
      );
      setState(() => _selectedIndex = 0);
      _renderMarkers();
      try {
        await _flyToLocation(
          lireNombre(item['latitude'])!,
          lireNombre(item['longitude'])!,
        );
      } catch (e) {
        debugPrint('Recentrage impossible : $e');
      }
    }
    if (mounted) await _openMarkerWindow([item]);
  }

  Future<void> _openCreateAlert() async {
    final bool? created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const NewReclamationPage()),
    );
    if (created == true && mounted) {
      _searchDebounce?.cancel();
      _searchController.clear();
      await _loadInitialData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      // Carte centrée initialement sur Oujda, avec recherche et commandes GPS.
      Stack(
        children: [
          MapWidget(
            key: const ValueKey("mapwidget"),
            viewport: CameraViewportState(
              center: Point(
                coordinates: Position(-1.898986, 34.655947694377964),
              ),
              zoom: 12.0,
            ),
            onMapCreated: _onMapCreated,
          ),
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
          Positioned(
            right: 24,
            bottom: 112,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FloatingActionButton.small(
                  heroTag: 'locate_me',
                  tooltip: 'Me localiser',
                  backgroundColor: Colors.white.withValues(alpha: 0.92),
                  foregroundColor: darkBlue,
                  onPressed: _isLocating || _demandeSuivi ? null : _locateMe,
                  child: _isLocating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location_rounded),
                ),
                const SizedBox(height: 8),
                FloatingActionButton.small(
                  heroTag: 'follow_location',
                  tooltip: _isFollowingLocation
                      ? 'Arrêter le suivi GPS'
                      : 'Suivre mes déplacements',
                  backgroundColor: _isFollowingLocation
                      ? darkBlue
                      : Colors.white.withValues(alpha: 0.92),
                  foregroundColor: _isFollowingLocation
                      ? Colors.white
                      : darkBlue,
                  onPressed: _isLocating || _demandeSuivi
                      ? null
                      : _toggleFollowLocation,
                  child: Icon(
                    _isFollowingLocation
                        ? Icons.navigation_rounded
                        : Icons.near_me_outlined,
                  ),
                ),
                if (_locationAccuracyMeters != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '± ${_locationAccuracyMeters!.round()} m',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: darkBlue,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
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
                if (_roleConnu && !_isEmploye && !_isLoadingAlerts) ...[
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

      // Les filtres de liste sont indépendants de la recherche sur la carte.
      MyReclamationsPage(
        isEmploye: _isEmploye,
        isLoading: _isLoadingAlerts,
        reclamations: _allReclamations,
        onRefresh: _loadInitialData,
        onSelectReclamation: _ouvrirDepuisListe,
      ),

      ProfilePage(
        isEmploye: _isEmploye,
        clientProfile: _clientProfile,
        isLoggingOut: _isLoggingOut,
        reclamations: _allReclamations,
        onLogout: logout,
      ),
    ];

    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: true,
      resizeToAvoidBottomInset: false,
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: _buildGlassNavBar(),
    );
  }

  Widget _buildStatusLegendPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
      ),
      child: const Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 4,
        children: [
          _LegendDot(color: statusNotApprovedRed, label: 'Refusée'),
          _LegendDot(color: statusInProgressAmber, label: 'En cours'),
          _LegendDot(color: statusFinishedGreen, label: 'Terminée'),
        ],
      ),
    );
  }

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
          filter: ui.ImageFilter.blur(sigmaX: 3, sigmaY: 3),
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
                      _onSearchSubmitted(q, centrer: true);
                    },
                    onChanged: _onSearchSubmitted,
                    textInputAction: TextInputAction.search,
                    style: const TextStyle(
                      color: Color(0xFF1A1D26),
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Rechercher une rue, catégorie ou statut…',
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
              filter: ui.ImageFilter.blur(sigmaX: 3, sigmaY: 3),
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
        FocusScope.of(context).unfocus();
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
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    color: isSelected ? activeColor : inactiveColor,
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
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

/// Réutiliser les images des repères de même catégorie, statut et effectif.
class _MarkerIconCache {
  static final Map<String, Uint8List> _cache = {};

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

    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(width / 2, 136),
        width: 34,
        height: 10,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.25),
    );

    final Path pointer = Path()
      ..moveTo(width / 2 - 20, 86)
      ..lineTo(width / 2, 136)
      ..lineTo(width / 2 + 20, 86)
      ..close();
    canvas.drawPath(pointer, Paint()..color = Colors.white);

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

    if (count != null && count > 1) {
      const Offset badgeCenter = Offset(width - 24, 24);
      canvas.drawCircle(badgeCenter, 22, Paint()..color = Colors.white);
      canvas.drawCircle(badgeCenter, 18, Paint()..color = darkBlue);
      final countPainter = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: '$count',
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      )..layout();
      countPainter.paint(
        canvas,
        badgeCenter - Offset(countPainter.width / 2, countPainter.height / 2),
      );
      countPainter.dispose();
    }

    iconPainter.dispose();
    final picture = recorder.endRecording();
    final ui.Image img = await picture.toImage(width.toInt(), height.toInt());
    picture.dispose();
    try {
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      img.dispose();
    }
  }
}
