import 'dart:math' as math;

const double kDistanceGroupeMetres = 5.0;

/// Distance à vol d’oiseau calculée par la formule de Haversine.
double distanceEnMetres(double lat1, double lon1, double lat2, double lon2) {
  const double rayonTerre = 6371000.0;
  double rad(double degres) => degres * math.pi / 180.0;

  final double dLat = rad(lat2 - lat1);
  final double dLon = rad(lon2 - lon1);
  final double sinLat = math.sin(dLat / 2.0);
  final double sinLon = math.sin(dLon / 2.0);
  final double a =
      sinLat * sinLat +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * sinLon * sinLon;
  final double c = 2.0 * math.asin(math.min(1.0, math.sqrt(a)));
  return rayonTerre * c;
}

double? lireNombre(Object? valeur) {
  final nombre = valeur is num
      ? valeur.toDouble()
      : double.tryParse(valeur?.toString() ?? '');
  return nombre != null && nombre.isFinite ? nombre : null;
}

/// Vérifier les deux coordonnées avant tout calcul de distance ou déplacement.
bool coordonneesValides(double? lat, double? lon) =>
    lat != null &&
    lon != null &&
    lat.isFinite &&
    lon.isFinite &&
    lat.abs() <= 90 &&
    lon.abs() <= 180;

bool positionValide(Map<String, dynamic> ligne) => coordonneesValides(
  lireNombre(ligne['latitude']),
  lireNombre(ligne['longitude']),
);

/// Viser le plus ancien signalement non résolu. À défaut, utiliser le
/// premier repère valide, comme lors du chargement d’une carte déjà traitée.
Map<String, dynamic>? cibleCarte(List<Map<String, dynamic>> lignes) {
  Map<String, dynamic>? premier;
  Map<String, dynamic>? cible;
  DateTime? dateCible;
  for (final ligne in lignes) {
    if (!positionValide(ligne)) continue;
    premier ??= ligne;
    if (ligne['statut'] == 'resolu') continue;
    final date = DateTime.tryParse(ligne['date_reclamation']?.toString() ?? '');
    if (cible == null ||
        (date != null && (dateCible == null || date.isBefore(dateCible)))) {
      cible = ligne;
      dateCible = date;
    }
  }
  return cible ?? premier;
}

/// Un groupe ne contient que les pannes de même catégorie à cinq mètres
/// au plus de son premier signalement, quelles que soient les limites de rue.
List<List<Map<String, dynamic>>> grouperReclamations(
  List<Map<String, dynamic>> toutes, {
  double distanceMax = kDistanceGroupeMetres,
}) {
  final List<List<Map<String, dynamic>>> groupes = [];

  for (final rec in toutes) {
    if (!positionValide(rec)) continue;
    bool ajoutee = false;
    for (final groupe in groupes) {
      final premier = groupe.first;
      if (premier['categorie'] != rec['categorie']) continue;

      final double distance = distanceEnMetres(
        lireNombre(premier['latitude'])!,
        lireNombre(premier['longitude'])!,
        lireNombre(rec['latitude'])!,
        lireNombre(rec['longitude'])!,
      );
      if (distance <= distanceMax) {
        groupe.add(rec);
        ajoutee = true;
        break;
      }
    }
    if (!ajoutee) groupes.add([rec]);
  }
  return groupes;
}

/// La fiche affiche aussi l’heure locale, la liste seulement le jour.
String formaterDate(dynamic valeur, {bool avecHeure = false}) {
  if (valeur == null) return 'Date inconnue';
  final DateTime? date = DateTime.tryParse(valeur.toString());
  if (date == null) return 'Date inconnue';
  final DateTime local = date.toLocal();
  String deux(int n) => n.toString().padLeft(2, '0');
  final String jour = '${deux(local.day)}/${deux(local.month)}/${local.year}';
  return avecHeure ? '$jour ${deux(local.hour)}:${deux(local.minute)}' : jour;
}
