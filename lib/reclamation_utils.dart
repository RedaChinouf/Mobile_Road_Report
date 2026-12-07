import 'dart:math' as math;

const double kDistanceGroupeMetres = 5.0;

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

double _enDouble(dynamic valeur) => (valeur as num).toDouble();

List<List<Map<String, dynamic>>> grouperReclamations(
  List<Map<String, dynamic>> toutes, {
  double distanceMax = kDistanceGroupeMetres,
}) {
  final List<List<Map<String, dynamic>>> groupes = [];

  for (final rec in toutes) {
    bool ajoutee = false;
    for (final groupe in groupes) {
      final premier = groupe.first;
      if (premier['categorie'] != rec['categorie']) continue;

      final double distance = distanceEnMetres(
        _enDouble(premier['latitude']),
        _enDouble(premier['longitude']),
        _enDouble(rec['latitude']),
        _enDouble(rec['longitude']),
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

String formaterDate(dynamic valeur, {bool avecHeure = false}) {
  if (valeur == null) return '';
  final DateTime? date = DateTime.tryParse(valeur.toString());
  if (date == null) return valeur.toString();
  final DateTime local = date.toLocal();
  String deux(int n) => n.toString().padLeft(2, '0');
  final String jour = '${deux(local.day)}/${deux(local.month)}/${local.year}';
  return avecHeure ? '$jour ${deux(local.hour)}:${deux(local.minute)}' : jour;
}