import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';

class ReclamationService {
  ReclamationService._();

  static SupabaseClient get _db => Supabase.instance.client;
  static const String _bucket = 'reclamation-photos';

  static const String statutEnCours = 'inprogress'; // Orange marker
  static const String statutRefuse = 'refuser';     // Red marker
  static const String statutResolu = 'resolu';      // Green marker

  static Future<bool> estEmploye() async {
    final String? uid = _db.auth.currentUser?.id;
    if (uid == null) return false;
    final ligne = await _db
        .from('employes')
        .select('user_id')
        .eq('user_id', uid)
        .maybeSingle();
    return ligne != null;
  }

  static Future<Map<String, dynamic>?> lireProfilClient() async {
    final String? uid = _db.auth.currentUser?.id;
    if (uid == null) return null;
    return await _db
        .from('client_information')
        .select('nom, prenom, date_naissance')
        .eq('user_id', uid)
        .maybeSingle();
  }

  static Future<void> deconnecter() => _db.auth.signOut();

  static Future<String> envoyerPhoto(Uint8List octets, int numero) async {
    final String uid = _db.auth.currentUser!.id;
    final String chemin =
        '$uid/${DateTime.now().millisecondsSinceEpoch}_$numero.jpg';
    await _db.storage.from(_bucket).uploadBinary(
          chemin,
          octets,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: false,
          ),
        );
    return chemin;
  }

  static Future<String> urlPhoto(String chemin) {
    return _db.storage.from(_bucket).createSignedUrl(chemin, 3600);
  }

  static Future<void> creerReclamation({
    required double longitude,
    required double latitude,
    required String routeName,
    required String categorie,
    required List<Uint8List> photos,
    required String description,
    required String dangerLevel,
  }) async {
    if (photos.length > 2) {
      throw Exception('Maximum 2 photos par réclamation.');
    }
    final List<String> chemins = [];
    try {
      for (int i = 0; i < photos.length; i++) {
        chemins.add(await envoyerPhoto(photos[i], i));
      }
      await _db.from('reclamation').insert({
        'longitude': longitude,
        'latitude': latitude,
        'route_name': routeName,
        'categorie': categorie,
        'photos': chemins,
        'description': description,
        'danger_level': dangerLevel,
      });
    } catch (e) {
      if (chemins.isNotEmpty) {
        try {
          await _db.storage.from(_bucket).remove(chemins);
        } catch (_) {}
      }
      rethrow;
    }
  }

  static Future<List<Map<String, dynamic>>> lireMesReclamations() async {
    final String? uid = _db.auth.currentUser?.id;
    if (uid == null) return [];
    final data = await _db
        .from('reclamation')
        .select()
        .eq('user_id', uid)
        .order('date_reclamation', ascending: false);
    return List<Map<String, dynamic>>.from(data);
  }

  static Future<List<Map<String, dynamic>>> lireToutesReclamations() async {
    final data = await _db
        .from('reclamation')
        .select()
        .order('date_reclamation', ascending: false);
    return List<Map<String, dynamic>>.from(data);
  }

  static Future<void> modifierStatutGroupe({
    required List<int> reclamationNrs,
    required String nouveauStatut,
  }) async {
    if (reclamationNrs.isEmpty) return;
    await _db
        .from('reclamation')
        .update({'statut': nouveauStatut})
        .inFilter('reclamation_nr', reclamationNrs);
  }
}