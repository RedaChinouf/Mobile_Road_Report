import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'reclamation_utils.dart';

/// Opérations sur les comptes, les signalements et les photos privées.
/// Les règles d’accès aux lignes et aux fichiers restent gérées par Supabase.
class ReclamationService {
  ReclamationService._();

  static SupabaseClient get _db => Supabase.instance.client;
  static const _bucket = 'reclamation-photos';
  static const tailleMaxPhoto = 5 * 1024 * 1024;

  // Les codes enregistrés doivent rester identiques pour les deux versions.
  static const statutEnCours = 'inprogress';
  static const statutRefuse = 'refuser';
  static const statutResolu = 'resolu';
  static const statutsAutorises = [statutEnCours, statutRefuse, statutResolu];
  static const categoriesAutorisees = [
    'tampon_manquant',
    'tranchee',
    'chute_arbre',
    'chaussee_degradee',
    'panne_eclairage',
    'feu_rouge_en_panne',
    'autre',
  ];
  static const niveauxDanger = {'bas', 'moyen', 'haut'};

  static String get _uid {
    final user = _db.auth.currentUser;
    if (user == null) {
      throw Exception(
        'Vous devez être connecté pour effectuer cette opération.',
      );
    }
    return user.id;
  }

  /// Le rôle détermine les données et les commandes accessibles à l’écran.
  static Future<bool> estEmploye() async {
    final ligne = await _db
        .from('employes')
        .select('user_id')
        .eq('user_id', _uid)
        .maybeSingle();
    return ligne != null;
  }

  static Future<Map<String, dynamic>?> lireProfilClient() async {
    return await _db
        .from('client_information')
        .select('nom, prenom, date_naissance')
        .eq('user_id', _uid)
        .maybeSingle();
  }

  static Future<void> deconnecter() => _db.auth.signOut();

  static void _verifierPhoto(Uint8List octets) {
    if (octets.isEmpty || octets.length > tailleMaxPhoto) {
      throw Exception('La photo est vide ou dépasse la limite de 5 Mo.');
    }
  }

  /// Enregistrer le chemin permanent en base et réserver le lien temporaire à la lecture.
  static Future<String> envoyerPhoto(Uint8List octets, int numero) async {
    _verifierPhoto(octets);
    if (numero < 0 || numero > 1) throw Exception('Numéro de photo invalide.');
    final chemin = '$_uid/${DateTime.now().microsecondsSinceEpoch}_$numero.jpg';
    await _db.storage
        .from(_bucket)
        .uploadBinary(
          chemin,
          octets,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: false,
          ),
        );
    return chemin;
  }

  /// Le lien signé expire au bout d’une heure. La miniature peut en demander un autre.
  static Future<String> urlPhoto(String chemin) async {
    if (_db.auth.currentUser == null) throw Exception('Session expirée.');
    if (chemin.trim().isEmpty) throw Exception('Chemin de photo invalide.');
    return _db.storage.from(_bucket).createSignedUrl(chemin.trim(), 3600);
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
    final route = routeName.trim();
    final desc = description.trim();
    if (!coordonneesValides(latitude, longitude)) {
      throw Exception('Coordonnées GPS invalides.');
    }
    if (route.length < 2 || route.length > 200) {
      throw Exception('Nom de route invalide.');
    }
    if (!categoriesAutorisees.contains(categorie)) {
      throw Exception('Catégorie invalide.');
    }
    if (!niveauxDanger.contains(dangerLevel)) {
      throw Exception('Niveau de danger invalide.');
    }
    if (desc.length > 1000) throw Exception('Description trop longue.');
    if (photos.length > 2) throw Exception('Deux photos maximum.');
    for (final photo in photos) {
      _verifierPhoto(photo);
    }
    if (await estEmploye()) {
      throw Exception(
        'Un compte employé ne peut pas créer une réclamation client.',
      );
    }

    final chemins = <String>[];
    try {
      for (int i = 0; i < photos.length; i++) {
        chemins.add(await envoyerPhoto(photos[i], i));
      }

      // Comme dans les deux sources, la base attribue le propriétaire, la date et le statut.
      await _db.from('reclamation').insert({
        'longitude': longitude,
        'latitude': latitude,
        'route_name': route,
        'categorie': categorie,
        'photos': chemins,
        'description': desc,
        'danger_level': dangerLevel,
      });
    } catch (_) {
      // En cas d’échec de l’envoi ou de l’insertion, retirer les photos déjà déposées.
      if (chemins.isNotEmpty) {
        try {
          await _db.storage.from(_bucket).remove(chemins);
        } catch (_) {
          // Préserver l’erreur initiale si le nettoyage échoue aussi.
        }
      }
      rethrow;
    }
  }

  /// L’historique complet permet de consulter aussi les signalements refusés.
  static Future<List<Map<String, dynamic>>> lireMesReclamations() async {
    return await _db
        .from('reclamation')
        .select()
        .eq('user_id', _uid)
        .order('date_reclamation', ascending: false);
  }

  static Future<List<Map<String, dynamic>>> lireToutesReclamations() async {
    if (_db.auth.currentUser == null) throw Exception('Session expirée.');
    return await _db
        .from('reclamation')
        .select()
        .order('date_reclamation', ascending: false);
  }

  /// Lecture limitée à la carte, sans les refus, pour un compte citoyen.
  static Future<List<Map<String, dynamic>>> lireMesReclamationsCarte() async {
    return await _db
        .from('reclamation')
        .select()
        .eq('user_id', _uid)
        .neq('statut', statutRefuse)
        .order('date_reclamation', ascending: false);
  }

  /// Lecture de la carte de l’agent, avec un filtre de statut facultatif.
  static Future<List<Map<String, dynamic>>> lireReclamationsCarteEmploye({
    String? statut,
  }) async {
    if (_db.auth.currentUser == null) throw Exception('Session expirée.');
    if (statut != null && !statutsAutorises.contains(statut)) {
      throw Exception('Statut invalide.');
    }
    var requete = _db.from('reclamation').select().neq('statut', statutRefuse);
    if (statut != null) requete = requete.eq('statut', statut);
    return await requete.order('date_reclamation', ascending: false);
  }

  /// Historique des traitements effectués par l’agent connecté.
  static Future<List<Map<String, dynamic>>> lireMesTraitements() async {
    return await _db
        .from('reclamation')
        .select()
        .eq('traite_par', _uid)
        .order('date_traitement', ascending: false);
  }

  static Future<void> modifierStatut({
    required int reclamationNr,
    required String nouveauStatut,
  }) => modifierStatutGroupe(
    reclamationNrs: [reclamationNr],
    nouveauStatut: nouveauStatut,
  );

  /// Une seule requête pour tous les numéros distincts. La base renseigne
  /// l’auteur et la date du traitement et contrôle les droits de l’agent.
  static Future<void> modifierStatutGroupe({
    required List<int> reclamationNrs,
    required String nouveauStatut,
  }) async {
    if (!statutsAutorises.contains(nouveauStatut)) {
      throw Exception('Statut non autorisé.');
    }
    final ids = reclamationNrs.toSet();
    if (ids.isEmpty) return;
    if (!await estEmploye()) {
      throw Exception('Modification réservée aux employés.');
    }
    final requete = _db.from('reclamation').update({'statut': nouveauStatut});
    final filtre = ids.length == 1
        ? requete.eq('reclamation_nr', ids.single)
        : requete.inFilter('reclamation_nr', ids.toList());
    final lignes = await filtre.select('reclamation_nr');
    final modifies = lignes
        .map((r) => int.tryParse(r['reclamation_nr'].toString()))
        .toSet();
    if (!modifies.containsAll(ids)) {
      throw Exception(
        'Modification incomplète. Actualisez les signalements pour vérifier les statuts.',
      );
    }
  }
}
