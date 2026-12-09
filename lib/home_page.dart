import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart' as geo;
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_colors.dart';
import 'login_page.dart';
import 'new_reclamation_page.dart';
import 'reclamation_detail_sheet.dart';
import 'reclamation_service.dart';
import 'reclamation_ui.dart';
import 'reclamation_utils.dart';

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
    _positionSubscription?.cancel();
    _renderVersion++;
    mapboxMap = null;
    _annotationManager = null;
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoadingAlerts = true);
    try {
      final bool isEmp = await ReclamationService.estEmploye();
      final List<Map<String, dynamic>> records = isEmp
          ? await ReclamationService.lireToutesReclamations()
          : await ReclamationService.lireMesReclamations();
      final profile = isEmp ? null : await ReclamationService.lireProfilClient();

      if (!mounted) return;
      setState(() {
        _isEmploye = isEmp;
        _allReclamations = records;
        _filteredReclamations = records;
        _clientProfile = profile;
        _isLoadingAlerts = false;
      });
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
      debugPrint('Logout error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to log out: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoggingOut = false);
      }
    }
  }

  Future<void> _onMapCreated(MapboxMap controller) async {
    mapboxMap = controller;

    try {
      await mapboxMap?.scaleBar.updateSettings(
        ScaleBarSettings(enabled: false),
      );

      _annotationManager =
          await controller.annotations.createPointAnnotationManager();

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

  Future<void> _openMarkerWindow(List<Map<String, dynamic>> groupe) async {
    final bool? updated = await afficherResumeReclamations(
      context,
      groupe,
      modeEmploye: _isEmploye,
    );
    if (updated == true) {
      await _loadInitialData();
    }
  }

  Future<void> _renderMarkers({bool flyToFirst = false}) async {
    final manager = _annotationManager;
    if (manager == null) return;

    final int version = ++_renderVersion;
    await manager.deleteAll();
    _groupesParMarqueur.clear();

    final List<List<Map<String, dynamic>>> groupes = _isEmploye
        ? grouperReclamations(_filteredReclamations)
        : _filteredReclamations.map((r) => [r]).toList();

    for (var index = 0; index < groupes.length; index++) {
      if (!mounted || version != _renderVersion) return;
      final groupe = groupes[index];
      if (groupe.isEmpty) continue;
      final premier = groupe.first;
      final latitude = premier['latitude'];
      final longitude = premier['longitude'];
      if (latitude is! num || longitude is! num) continue;
      final double lat = latitude.toDouble();
      final double lng = longitude.toDouble();
      if (!lat.isFinite || !lng.isFinite || lat < -90 || lat > 90 || lng < -180 || lng > 180) continue;
      final String catCode = (premier['categorie'] as String?) ?? 'autre';
      final String statut = (premier['statut'] as String?) ?? 'inprogress';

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
      _groupesParMarqueur[annotation.id] = groupe;

      // Laisse Flutter traiter les frames pendant l'ajout de grandes séries.
      if (index > 0 && index % 20 == 0) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    if (flyToFirst && groupes.isNotEmpty && version == _renderVersion) {
      // Cherche le premier point valide pour éviter un cast invalide.
      for (final groupe in groupes) {
        if (groupe.isEmpty) continue;
        final lat = groupe.first['latitude'];
        final lng = groupe.first['longitude'];
        if (lat is num && lng is num && lat.toDouble().isFinite &&
            lng.toDouble().isFinite && lat >= -90 && lat <= 90 &&
            lng >= -180 && lng <= 180) {
          await _flyToLocation(lat.toDouble(), lng.toDouble(), zoom: 13.5);
          break;
        }
      }
    }
  }

  Future<void> _locateMe() async {
    if (_isLocating) return;

    final map = mapboxMap;
    if (map == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('La carte est encore en cours de chargement.')),
      );
      return;
    }

    setState(() => _isLocating = true);

    try {
      final bool serviceEnabled =
          await geo.Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Activez le GPS pour vous localiser.'),
            action: SnackBarAction(
              label: 'Paramètres',
              onPressed: () {
                geo.Geolocator.openLocationSettings();
              },
            ),
          ),
        );
        return;
      }

      geo.LocationPermission permission =
          await geo.Geolocator.checkPermission();

      if (permission == geo.LocationPermission.denied) {
        permission = await geo.Geolocator.requestPermission();
      }

      final bool permissionGranted =
          permission == geo.LocationPermission.whileInUse ||
          permission == geo.LocationPermission.always;

      if (!permissionGranted) {
        if (!mounted) return;

        final bool permanentlyDenied =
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
                    onPressed: () {
                      geo.Geolocator.openAppSettings();
                    },
                  )
                : null,
          ),
        );
        return;
      }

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

      await _flyToLocation(
        position.latitude,
        position.longitude,
        zoom: 16.0,
      );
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
      debugPrint('Location error: $e');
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
    final granted = permission == geo.LocationPermission.whileInUse ||
        permission == geo.LocationPermission.always;
    if (!granted && mounted) {
      final permanentlyDenied = permission == geo.LocationPermission.deniedForever;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(permanentlyDenied
              ? 'Autorisez la localisation dans les paramètres de l’application.'
              : 'L’autorisation de localisation est nécessaire.'),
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

  Future<void> _toggleFollowLocation() async {
    if (_isFollowingLocation) {
      await _positionSubscription?.cancel();
      _positionSubscription = null;
      if (mounted) setState(() => _isFollowingLocation = false);
      return;
    }

    if (mapboxMap == null || !await _ensureLocationPermission()) return;
    if (!mounted) return;

    setState(() => _isFollowingLocation = true);
    const settings = geo.LocationSettings(
      accuracy: geo.LocationAccuracy.high,
      distanceFilter: 10,
    );

    _positionSubscription = geo.Geolocator.getPositionStream(
      locationSettings: settings,
    ).listen(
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
          debugPrint('Follow location camera error: $e');
        }
      },
      onError: (Object error) {
        debugPrint('Follow location stream error: $error');
        if (!mounted) return;
        setState(() => _isFollowingLocation = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Suivi GPS interrompu.')),
        );
      },
    );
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

  void _onSearchSubmitted(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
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

      // Ne déplace pas la caméra à chaque frappe : cela provoquait
      // des animations concurrentes et des saccades sur la carte.
      _renderMarkers(flyToFirst: false);
    });
  }

  Future<void> _openCreateAlert() async {
    final bool? created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const NewReclamationPage()),
    );
    if (created == true) {
      await _loadInitialData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      // Tab 0: Full-Screen Map + Floating Glass Search Bar
      Stack(
        children: [
          MapWidget(
            key: const ValueKey("mapwidget"),
            viewport: CameraViewportState(
              center: Point(
                coordinates: Position(
                  -1.898986,
                  34.655947694377964,
                ),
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
                  onPressed: _isLocating ? null : _locateMe,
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
                  backgroundColor: _isFollowingLocation ? darkBlue : Colors.white.withValues(alpha: 0.92),
                  foregroundColor: _isFollowingLocation ? Colors.white : darkBlue,
                  onPressed: _toggleFollowLocation,
                  child: Icon(_isFollowingLocation
                      ? Icons.navigation_rounded
                      : Icons.near_me_outlined),
                ),
                if (_locationAccuracyMeters != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '± ${_locationAccuracyMeters!.round()} m',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: darkBlue),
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

      // Tab 1: Road Alerts
      SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    _isEmploye ? 'Tous les signalements' : 'Mes signalements',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: darkBlue,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: _loadInitialData,
                    icon: const Icon(Icons.refresh_rounded, color: darkBlue),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _isLoadingAlerts
                    ? const Center(child: CircularProgressIndicator())
                    : _allReclamations.isEmpty
                        ? Center(
                            child: Text(
                              'Aucun signalement enregistré.',
                              style: TextStyle(
                                color: Colors.black.withValues(alpha: 0.55),
                              ),
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: _loadInitialData,
                            child: ListView.separated(
                              padding: const EdgeInsets.only(bottom: 120),
                              itemCount: _allReclamations.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final item = _allReclamations[index];
                                final cat = categorieParCode(item['categorie']);
                                final statut = item['statut'] as String?;
                                return Card(
                                  elevation: 1,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: ListTile(
                                    onTap: () async {
                                      setState(() => _selectedIndex = 0);
                                      await _flyToLocation(
                                        (item['latitude'] as num).toDouble(),
                                        (item['longitude'] as num).toDouble(),
                                      );
                                      if (mounted) _openMarkerWindow([item]);
                                    },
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
                                    subtitle: Text(
                                      '${item['route_name']} · '
                                      '${formaterDate(item['date_reclamation'])}',
                                    ),
                                    trailing: buildStatutBadge(statut),
                                  ),
                                );
                              },
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),

      // Tab 2: Profile
      SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircleAvatar(
                  radius: 36,
                  backgroundColor: darkBlue,
                  child: Icon(
                    Icons.person_rounded,
                    size: 40,
                    color: amber,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  _clientProfile != null
                      ? '${_clientProfile!['prenom'] ?? ''} ${_clientProfile!['nom'] ?? ''}'
                          .trim()
                      : (_isEmploye ? 'Agent RoadAlert' : 'Citoyen RoadAlert'),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: darkBlue,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  Supabase.instance.client.auth.currentUser?.email ?? '',
                  style: TextStyle(color: Colors.black.withValues(alpha: 0.6)),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: _isLoggingOut ? null : logout,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: darkBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: _isLoggingOut
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.logout),
                  label: Text(_isLoggingOut ? 'Logging out...' : 'Logout'),
                ),
              ],
            ),
          ),
        ),
      ),
    ];

    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: true,
      resizeToAvoidBottomInset: false,
      body: IndexedStack(
        index: _selectedIndex,
        children: pages,
      ),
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
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _LegendDot(color: ui.Color.fromARGB(255, 255, 6, 2), label: 'Non approuvée'),
          SizedBox(width: 12),
          _LegendDot(color: statusInProgressAmber, label: 'En cours'),
          SizedBox(width: 12),
          _LegendDot(color: ui.Color.fromARGB(255, 3, 189, 12), label: 'Terminée'),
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
                      hintText: 'Search city, street, or alert...',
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
                      label: 'Map',
                    ),
                    _buildNavItem(
                      index: 1,
                      icon: Icons.warning_amber_rounded,
                      selectedIcon: Icons.warning_rounded,
                      label: 'Alerts',
                    ),
                    _buildNavItem(
                      index: 2,
                      icon: Icons.person_outline_rounded,
                      selectedIcon: Icons.person_rounded,
                      label: 'Profile',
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

    canvas.drawCircle(circleCenter, circleRadius, Paint()..color = Colors.white);
    canvas.drawCircle(circleCenter, circleRadius - 6, Paint()..color = pinColor);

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
    }

    final ui.Image img = await recorder.endRecording().toImage(
      width.toInt(),
      height.toInt(),
    );
    final ByteData? data = await img.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  }
}