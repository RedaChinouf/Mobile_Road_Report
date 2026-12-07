// TOUTES les fonctions qui parlent à Supabase pour les réclamations.
// Les écrans n'appellent jamais Supabase directement : ils passent par ici.

import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
//================================================================
// CLASSE : ReclamationService
// Cette classe centralise toutes les opérations liées aux réclamations dans Supabase.

// Les pages Flutter (home_page.dart, formulaire, etc.) appellent les méthodes de cette classe au lieud'effectuer directement des requêtes SQL.

// Avantages :
//- Code organisé et réutilisable.
//- Moins de duplication dans les pages.
//- Gestion centralisée des erreurs.
//- Séparation entre interface et accès aux données.
//
// IMPORTANT : Les protections réelles restent dans
// Supabase (RLS, permissions, triggers et Storage policies).
//Les vérifications Flutter ne remplacent pas la sécurité SQL.
// =======================================================

class ReclamationService {
  /// Constructeur privé :
  /// empêche de créer directement un objet ReclamationService.
  /// Cette classe est utilisée comme une boîte à outils avec des méthodes statiques.
  ReclamationService._();

  // Retourne le client Supabase déjà initialisé dans main.dart.
  // Supabase.instance.client permet d'accéder :
  // - à Auth pour l'utilisateur connecté ;
  // - à la base PostgreSQL ;
  // - au Storage pour les photos ;
  // - à Realtime pour les changements en direct.
  static SupabaseClient get _db =>
      Supabase.instance.client;

  /// Nom du bucket privé où sont enregistrées les photos.
  /// Le bucket doit déjà exister dans Supabase Storage.
  static const String _bucket = 'reclamation-photos';

  // =======================================================
  // STATUTS DES RÉCLAMATIONS
  static const String statutEnCours = 'inprogress';
  static const String statutRefuse = 'refuser';
  static const String statutResolu = 'resolu';

  // Cette liste permet de vérifier les valeurs avantd'envoyer une modification à Supabase.
  /// Attention : cette vérification Flutter ne suffit pas.
  /// La base doit également imposer une contrainte SQL et réserver les modifications aux employés.
  static const List<String> statutsAutorises = [
    statutEnCours,
    statutRefuse,
    statutResolu,
  ];

  // =======================================================
  // CATÉGORIES DES PANNES

  // Codes des catégories acceptées par la base.
  // Il faut que ces codes correspondent exactement aux valeurs autorisées dans la contrainte SQL de la table reclamation.
  static const List<String> categoriesAutorisees = [
    'tampon_manquant',
    'tranchee',
    'chute_arbre',
    'chaussee_degradee',
    'panne_eclairage',
    'feu_rouge_en_panne',
    'autre',
  ];

  // =======================================================
  // SESSION ET IDENTITÉ DE L'UTILISATEUR

  // Si aucun utilisateur n'est connecté, on lance une exception au lieu de continuer avec un UID nul.
  // Cette méthode évite notamment les erreurs liées à l'utilisation de currentUser!.id sans vérification.
  // L'UUID n'est pas envoyé par le client dans INSERT :
  // la base doit déterminer le propriétaire avec auth.uid().
  static String get _uid {
    final user = _db.auth.currentUser;

    // Vérifier qu'une session utilisateur existe.
    if (user == null) {
      throw Exception(
        'Vous devez être connecté pour effectuer cette opération.',
      );
    }

    // Retourner l'UUID de l'utilisateur authentifié.
    return user.id;
  }

  // Vérifie si l'utilisateur connecté est un employé.
  // Si une ligne existe, il est reconnu comme employé. Sinon, il est considéré comme client.
  // Cette méthode sert à orienter la navigation Flutter.
  // L'autorisation d'accès aux données est contrôlée par les policies RLS.
  static Future<bool> estEmploye() async {
    // Récupérer l'identifiant du compte connecté.
    final uid = _uid;

    // Chercher cet utilisateur dans la table employes.
    final ligne = await _db
        .from('employes')
        .select('user_id')
        .eq('user_id', uid)
        .maybeSingle();

    // maybeSingle retourne null si aucune ligne n'existe.
    // Une ligne trouvée signifie que le compte est employé.
    return ligne != null;
  }

  // Déconnecte l'utilisateur de Supabase Auth.
  // Supabase invalide la session locale et l'application doit ensuite retourner à l'écran de connexion.
  static Future<void> deconnecter() async {
    await _db.auth.signOut();
  }

  // =======================================================
  // GESTION DES PHOTOS

  // Envoie une photo dans le bucket Storage privé.
  // Paramètres :
  // - octets : contenu binaire de la photo JPEG compressée ;
  // - numero : numéro de la photo (0 ou 1).
  // Le dossier est associé au UUID du propriétaire.
  //
  // La méthode retourne le chemin du fichier et non une URL publique ou signée.
  /// Le chemin sera enregistré dans la colonne photos de la table reclamation.
  static Future<String> envoyerPhoto(
    Uint8List octets,
    int numero,
  ) async {
    // Vérifier la session et récupérer l'UUID du client.
    final uid = _uid;

    // Refuser un fichier vide.
    if (octets.isEmpty) {
      throw Exception('La photo est vide.');
    }

    // Limiter le numéro aux deux photos autorisées.
    if (numero < 0 || numero > 1) {
      throw Exception('Numéro de photo invalide.');
    }

    // Créer un nom de fichier unique.
    // microsecondsSinceEpoch réduit le risque de collision.
    // Le numéro distingue les photos d'une même réclamation.
    final chemin =
        '$uid/${DateTime.now().microsecondsSinceEpoch}_$numero.jpg';

    // Envoyer le fichier dans le bucket Storage.

    await _db.storage
        .from(_bucket)
        .uploadBinary(
          chemin,
          octets,

          // Définir les options du fichier.
          fileOptions: const FileOptions(
            // Le fichier envoyé est un JPEG.
            contentType: 'image/jpeg',

            // Ne pas écraser un fichier existant.
            upsert: false,
          ),
        );

    // Retourner uniquement le chemin Storage.
    // La base ne doit pas stocker une URL signée expirante.
    return chemin;
  }

  // Génère une URL temporaire pour afficher une photo privée.
  // Paramètre :
  // - chemin : chemin de la photo enregistré en base.
  // La durée de validité est de 3600 secondes, soit 1 heure.
  // Après expiration, il suffit de générer une nouvelle URL.
  // L'expiration du lien ne supprime pas la photo du Storage.
  // L'accès doit rester protégé par les policies Storage.
  static Future<String> urlPhoto(String chemin) async {
    // Vérifier qu'un utilisateur est connecté.
    _uid;

    // Refuser un chemin vide.
    if (chemin.trim().isEmpty) {
      throw Exception('Chemin de photo invalide.');
    }

    // Générer une URL signée temporaire.
    return await _db.storage
        .from(_bucket)
        .createSignedUrl(
          chemin,
          60 * 60, // 3600 secondes = 1 heure
        );
  }

  // =======================================================
  // CRÉATION D'UNE RÉCLAMATION
  // Crée une nouvelle réclamation.
  // Étapes :
  // 1. Vérifier que le client est connecté.
  // 2. Vérifier les coordonnées GPS.
  // 3. Vérifier la route, la catégorie et le danger.
  // 4. Vérifier la description et le nombre de photos.
  // 5. Envoyer les photos au Storage.
  // 6. Insérer les informations dans reclamation.
  // 7. Supprimer les photos si l'insertion échoue.
  //
  // La base doit remplir automatiquement :
  // - user_id avec auth.uid() ;
  // - date_reclamation avec now() ;
  // - statut avec inprogress ;
  // - traite_par avec null ;
  // - date_traitement avec null.
  //
  /// Ces champs ne sont donc pas envoyés par Flutter.
  static Future<void> creerReclamation({
    required double longitude,
    required double latitude,
    required String routeName,
    required String categorie,
    required List<Uint8List> photos,
    required String description,
    required String dangerLevel,
  }) async {
    // Vérifier la session avant toute opération.
     _uid;

    // Refuser la création depuis un compte employé.
    // C'est une vérification d'interface supplémentaire :
    // la vraie sécurité reste assurée par RLS et le trigger SQL.
    if (await estEmploye()) {
      throw Exception(
        'Un compte employé ne peut pas créer une réclamation client.',
      );
    }

    // Nettoyer les espaces.
    final route = routeName.trim();
    final desc = description.trim();

    // ============================================================
    // Vérification des coordonnées GPS

    // La longitude doit être comprise entre -180 et 180.
    if (longitude < -180 || longitude > 180) {
      throw Exception('Longitude invalide.');
    }

    // La latitude doit être comprise entre -90 et 90.
    if (latitude < -90 || latitude > 90) {
      throw Exception('Latitude invalide.');
    }

    // ============================================================
    // Vérification du nom de la route
    // Le nom doit contenir au minimum 2 caractères.
    // La longueur maximale autorisée est de 200.
    if (route.length < 2 || route.length > 200) {
      throw Exception('Nom de route invalide.');
    }

    // ============================================================
    // Vérification de la catégorie
    // Refuser toute catégorie non prévue dans la base.
    if (!categoriesAutorisees.contains(categorie)) {
      throw Exception('Catégorie invalide.');
    }

    // ============================================================
    // Vérification du niveau de danger
    // Trois valeurs sont autorisées : bas, moyen et haut.
  
    if (!['bas', 'moyen', 'haut'].contains(dangerLevel)) {
      throw Exception('Niveau de danger invalide.');
    }

    // ============================================================
    // Vérification de la description
    // La description ne doit pas dépasser 1000 caractères.
    if (desc.length > 1000) {
      throw Exception('Description trop longue.');
    }

    // ============================================================
    // Vérification du nombre de photos
    // Une réclamation peut contenir 0, 1 ou 2 photos.
   if (photos.length > 2) {
      throw Exception('Maximum 2 photos.');
    }

    // Vérifier que chaque photo est non vide
    // et ne dépasse pas 5 Mo.
    const int tailleMaxPhoto = 5 * 1024 * 1024;

    for (final photo in photos) {
      if (photo.isEmpty) {
        throw Exception('Une photo est vide.');
      }

      if (photo.length > tailleMaxPhoto) {
        throw Exception(
          'Chaque photo doit être inférieure ou égale à 5 Mo.',
        );
      }
    }

    // Liste qui contiendra les chemins des photos uploadées.
    final chemins = <String>[];

    try {
      // ============================================================
      // Envoyer les photos avant l'insertion SQL
      // Parcourir la liste des photos sélectionnées.
      for (int i = 0; i < photos.length; i++) {
        // Envoyer chaque photo et récupérer son chemin.
        final chemin = await envoyerPhoto(photos[i], i);

        // Ajouter le chemin à la liste.
        chemins.add(chemin);
      }

      // ============================================================
      // Insérer la réclamation dans PostgreSQL
      // On n'envoie pas user_id :
      // la base doit utiliser auth.uid().
      //
      // On n'envoie pas non plus les champs de traitement :
      // ils sont gérés par les valeurs par défaut et triggers.
      await _db.from('reclamation').insert({
        'longitude': longitude,
        'latitude': latitude,
        'route_name': route,
        'categorie': categorie,
        'photos': chemins,
        'description': desc,
        'danger_level': dangerLevel,
      });
    } catch (e) {
      // ============================================================
      // Nettoyage si une étape échoue
      // Si des photos ont été uploadées, essayer de les
      // supprimer pour éviter des fichiers orphelins.
      if (chemins.isNotEmpty) {
        try {
          await _db.storage
              .from(_bucket)
              .remove(chemins);
        } catch (_) {
          // Si le nettoyage échoue, ne pas masquer
          // l'erreur initiale de création de réclamation.
          //
          // Une tâche de nettoyage pourra supprimer
          // les fichiers orphelins ultérieurement.
        }
      }

      // Relancer l'erreur pour que l'écran puisse l'afficher.
      rethrow;
    }
  }

  // =======================================================
  // RÉCLAMATIONS DU CLIENT
  // Récupère toutes les réclamations du client connecté.
  // Les réclamations refusées sont incluses.
  // Le filtre user_id permet de demander uniquement
  // les réclamations de l'utilisateur courant.
  // La policy RLS doit également imposer user_id = auth.uid().
  static Future<List<Map<String, dynamic>>>
      lireMesReclamations() async {
    // Récupérer l'UUID du client connecté.
    final uid = _uid;

    // Sélectionner ses réclamations.
    final data = await _db
        .from('reclamation')
        .select()
        .eq('user_id', uid)
        .order(
          'date_reclamation',
          ascending: false,
        );

    // Convertir le résultat Supabase en liste Dart.
    return List<Map<String, dynamic>>.from(data);
  }

  // Récupère les réclamations du client pour sa carte.
  // Les réclamations refusées sont exclues.
  // Les réclamations en cours et résolues restent visibles.
  static Future<List<Map<String, dynamic>>>
      lireMesReclamationsCarte() async {
    // UUID du client actuellement connecté.
    final uid = _uid;

    // Récupérer uniquement ses réclamations non refusées.
    final data = await _db
        .from('reclamation')
        .select()
        .eq('user_id', uid)
        .neq('statut', statutRefuse)
        .order(
          'date_reclamation',
          ascending: false,
        );

    // Transformer les données reçues en liste Dart.
    return List<Map<String, dynamic>>.from(data);
  }

  // =======================================================
  // RÉCLAMATIONS DE L'EMPLOYÉ
  // Récupère toutes les réclamations non refusées
  // accessibles à l'employé connecté.
  // Le paramètre statut est facultatif :
  // - null : en cours et résolues ;
  // - inprogress : uniquement les réclamations en cours ;
  // - resolu : uniquement les réclamations résolues.
  //
  // La RLS doit vérifier que l'utilisateur est employé et l'autoriser à lire toutes les réclamations.
  static Future<List<Map<String, dynamic>>>
      lireReclamationsCarteEmploye({
    String? statut,
  }) async {
    // Vérifier que le statut demandé est autorisé.
    if (statut != null &&
        !statutsAutorises.contains(statut)) {
      throw Exception('Statut invalide.');
    }

    // Vérifier qu'un utilisateur est connecté.
    _uid;

    // Construire la requête de base.
    // Les réclamations refusées sont exclues.
    var requete = _db
        .from('reclamation')
        .select()
        .neq('statut', statutRefuse);

    // Ajouter un filtre si un statut est demandé.
    if (statut != null) {
      requete = requete.eq('statut', statut);
    }

    // Trier les réclamations de la plus récente à la plus ancienne.
    final data = await requete.order(
      'date_reclamation',
      ascending: false,
    );

    // Convertir les données en liste Dart.
    return List<Map<String, dynamic>>.from(data);
  }

  // Récupère les réclamations traitées par l'employé connecté.
  // Le filtre traite_par permet de retrouver l'employé
  // qui a effectué le traitement.
  //
  // La base doit enregistrer automatiquement traite_par
  // et date_traitement lorsqu'un statut est modifié.
  static Future<List<Map<String, dynamic>>>
      lireMesTraitements() async {
    // UUID de l'employé connecté.
    final uid = _uid;

    // Sélectionner les réclamations traitées par lui.
    final data = await _db
        .from('reclamation')
        .select()
        .eq('traite_par', uid)
        .order(
          'date_traitement',
          ascending: false,
        );

    // Convertir le résultat en liste Dart.
    return List<Map<String, dynamic>>.from(data);
  }

  // =======================================================
  // Modifie le statut d'une réclamation.
  //
  // Cette méthode est destinée aux boutons de l'employé.
  //
  // Le trigger SQL doit remplir automatiquement :
  // - traite_par ;
  // - date_traitement.
  //
  // La RLS doit interdire les modifications aux clients.
  static Future<void> modifierStatut({
    required int reclamationNr,
    required String nouveauStatut,
  }) async {
    // Vérifier qu'un utilisateur est connecté.
    _uid;

    // Refuser les valeurs de statut inconnues.
    if (!statutsAutorises.contains(nouveauStatut)) {
      throw Exception('Statut non autorisé.');
    }

    // Mettre à jour le statut de la réclamation.
    //
    // Le select final permet de vérifier qu'une ligne
    // a réellement été modifiée.
    final resultat = await _db
        .from('reclamation')
        .update({
          'statut': nouveauStatut,
        })
        .eq('reclamation_nr', reclamationNr)
        .select('reclamation_nr');

    // Si aucune ligne n'est retournée :
    // - la réclamation n'existe pas ;
    // - ou l'utilisateur n'est pas autorisé à la modifier.
    if (resultat.isEmpty) {
      throw Exception(
        'Réclamation introuvable ou modification non autorisée.',
      );
    }
  }

  // Modifie le statut de plusieurs réclamations.
  //
  // Exemple :
  // modifierStatutGroupe(reclamationNrs: [10, 11, 12], nouveauStatut: 'resolu', );
  //
  // Cette méthode est utile lorsqu'un employé sélectionne plusieurs marqueurs sur la carte.
  //
  /// La RLS doit toujours réserver cette opération
  /// aux employés.
  static Future<void> modifierStatutGroupe({
    required List<int> reclamationNrs,
    required String nouveauStatut,
  }) async {
    // Vérifier la session.
    _uid;

    // Vérifier le statut demandé.
    if (!statutsAutorises.contains(nouveauStatut)) {
      throw Exception('Statut non autorisé.');
    }

    // Supprimer les doublons éventuels dans les numéros.
    final ids = reclamationNrs.toSet().toList();

    // Si la liste est vide, aucune requête n'est nécessaire.
    if (ids.isEmpty) return;

    // Modifier le statut des réclamations sélectionnées.
    final resultat = await _db
        .from('reclamation')
        .update({
          'statut': nouveauStatut,
        })
        .inFilter('reclamation_nr', ids)
        .select('reclamation_nr');

    // Vérifier que toutes les lignes attendues ont effectivement été modifiées.
    if (resultat.isEmpty) {
      throw Exception(
        'Aucune réclamation modifiée ou action non autorisée.',
      );
    }
  }
}
