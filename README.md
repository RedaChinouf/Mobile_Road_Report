# RoadAlert
---

## Lancement depuis VS Code et comptes de démonstration

Cette section explique comment lancer **RoadAlert** depuis Visual Studio Code et tester les espaces citoyen et employé.

### 1. Choisir un appareil

1. Ouvrir le projet dans **Visual Studio Code**.
2. Démarrer un émulateur Android depuis Android Studio, ou connecter un téléphone Android personnel à l'ordinateur et activer le débogage USB.
3. Dans VS Code, cliquer sur le nom de l'appareil affiché dans la barre d'état, puis sélectionner l'émulateur ou le téléphone souhaité.
4. Pour vérifier les appareils détectés, ouvrir le terminal intégré de VS Code.

### 2. Lancer l'application

Dans le terminal intégré de VS Code, exécuter les commandes suivantes :

```powershell
cd .\Code_Source\
flutter run --dart-define-file=.env
```

La première commande permet d'accéder au dossier du code source. La deuxième lance l'application sur l'appareil sélectionné en utilisant les paramètres définis dans le fichier `.env`.

**Remarque :** vérifier que le fichier `.env` est présent à l'emplacement attendu et qu'il contient les paramètres nécessaires au lancement.

### 3. Comptes de démonstration

Les comptes suivants permettent de tester l'espace employé :

| E-mail | Mot de passe |
|---|---|
| `aymane@gmail.com` | `abcd1234` |
| `abdo@gmail.com` | `abdoabdo` |
| `employe2@gmail.com` | `12345678` |

Pour tester l'espace citoyen, deux possibilités sont disponibles :

- **Créer un nouveau compte :** depuis l'écran d'inscription de l'application, renseigner les informations demandées, puis se connecter avec le compte créé.
- **Utiliser le compte de démonstration existant :**

| E-mail | Mot de passe |
|---|---|
| `tabibi@gmail.com` | `reclamation` |


**Application mobile de signalement et de suivi des problèmes routiers**

<p align="center">
  <strong>Flutter · Dart · Mapbox · Supabase · PostgreSQL</strong>
</p>

<p align="center">
  <a href="#parcours">Parcours</a> ·
  <a href="#installation">Installation</a> ·
  <a href="#architecture">Architecture</a> ·
  <a href="#cartographie">Cartographie</a> ·
  <a href="#verification">Vérification</a> ·
  <a href="#equipe">Équipe</a>
</p>

Deux voisins signalent le même lampadaire en panne. Chacun veut connaître la suite donnée à sa demande. L’employé chargé du secteur veut retrouver les deux photos et décider si une seule intervention suffit.

**RoadAlert** conserve une fiche par déclaration et regroupe les signalements proches sur la carte de l’employé. Celui-ci peut examiner chaque fiche avant de mettre à jour un dossier ou tout le groupe. Après actualisation, chaque citoyen retrouve la décision dans son espace personnel.

| Types de problème | Niveaux de danger | Photos par fiche | Rayon de regroupement |
| :---: | :---: | :---: | :---: |
| **7** | **3** | **0 à 2** | **5 m** |

<a id="parcours"></a>
## Parcours dans l’application

| Action | Citoyen | Employé |
|---|---|---|
| Accéder à l’application | Crée son compte puis se connecte | Se connecte avec un compte habilité |
| Déclarer un problème | Utilise le bouton **+** sur la carte | Consulte les déclarations reçues |
| Retrouver un dossier | Filtre ses fiches par statut | Filtre les fiches accessibles par niveau de danger |
| Explorer la carte | Voit ses repères individuels | Voit les groupes de même catégorie |
| Suivre le traitement | Consulte la décision après actualisation | Met à jour une fiche ou un groupe |

### Déclarer un incident

1. Dans **Carte**, toucher **+** et sélectionner une catégorie.
2. Autoriser la localisation, puis vérifier le nom de la rue. Si la recherche d’adresse échoue, saisir la rue en conservant le point GPS.
3. Choisir le niveau de danger. Ajouter, si utile, une description et une ou deux photos.
4. Toucher **Envoyer le signalement**. Dans **Alertes**, ouvrir la fiche pour consulter son état.

> **Exemple de description**  
> « Le deuxième lampadaire après le passage piéton reste éteint le soir. Les deux lampadaires voisins fonctionnent. »

<details>
<summary><b>Catégories et limites du formulaire</b></summary>

| Champ | Règle |
|---|---|
| Catégorie | Tampon manquant, tranchée ou nid-de-poule, chute d’arbre, chaussée dégradée, panne d’éclairage, feu rouge en panne, autre |
| Position | Coordonnées valides obligatoires. La demande GPS expire après 15 secondes, puis la recherche de rue dispose de 10 secondes. |
| Rue | De 2 à 200 caractères |
| Description | Facultative, jusqu’à 1 000 caractères |
| Danger | Bas, moyen ou haut. Le niveau moyen est présélectionné. |
| Photos | Caméra ou galerie. Conversion en JPEG sans métadonnées EXIF, avec une limite de 5 Mo par photo. |

</details>

### Traiter une déclaration

L’employé ouvre une ligne de la liste pour examiner **une fiche précise**. Un appui sur un repère peut ouvrir plusieurs fiches. La commande collective, placée après les fiches, indique le nombre de déclarations concernées.

| Statut affiché | Valeur enregistrée | Lecture |
|---|---|---|
| 🟠 En cours | `inprogress` | Le dossier est en cours de traitement. |
| 🔴 Refusée | `refuser` | La déclaration n’a pas été approuvée. |
| 🟢 Résolue | `resolu` | L’intervention est indiquée comme terminée. |

**Le danger et le statut sont indépendants.** Le citoyen estime le danger au moment de la déclaration. L’employé met ensuite à jour le statut de traitement.

<a id="installation"></a>
## Installation et lancement

Préparer Git, le SDK Flutter compatible avec `pubspec.yaml`, un téléphone ou un émulateur Android, ainsi qu’un projet Supabase et un jeton public Mapbox. Pour tester la déclaration sur émulateur, lui attribuer une position GPS.

### 1. Récupérer le projet

~~~bash
git clone https://github.com/RedaChinouf/Mobile_Road_Report.git
cd Mobile_Road_Report
flutter doctor
flutter pub get
~~~

Exécuter les commandes Flutter depuis le dossier qui contient `pubspec.yaml`. Si le dépôt est privé, utiliser un compte GitHub disposant des droits de lecture.

### 2. Relier les services

| Service | Configuration à vérifier |
|---|---|
| Supabase Auth | Fournir l’URL du projet et la clé publique prévue pour le client Flutter. Activer la connexion par e-mail et mot de passe. |
| PostgreSQL | Vérifier les tables `client_information`, `employes` et `reclamation`, ainsi que les règles d’accès propres à chaque rôle. |
| Supabase Storage | Vérifier le compartiment privé `reclamation-photos`, les droits sur les fichiers et la génération des liens temporaires. |
| Mapbox | Configurer le jeton public utilisé à l’initialisation de la carte. |
| Android | Vérifier les autorisations de localisation et l’accès aux photos sur l’appareil de test. |

Les noms des paramètres dépendent de l’initialisation du projet. Consulter `lib/main.dart` et `lib/reclamation_service.dart` avant de renseigner les valeurs. Pour une nouvelle base, récupérer le schéma SQL et les politiques de l’équipe. Le tableau ci-dessus décrit les prérequis et ne crée aucune table.

> [!IMPORTANT]
> Conserver les clés secrètes et la clé Supabase `service_role` côté serveur. Vérifier les politiques d’accès aux lignes et aux fichiers avec deux comptes citoyens distincts et un compte employé.

### 3. Lancer sur un appareil

~~~bash
flutter devices
flutter analyze
flutter run
~~~

Si plusieurs appareils sont disponibles, utiliser `flutter run -d ID_APPAREIL` en remplaçant `ID_APPAREIL` par l’identifiant affiché. Pour le parcours employé, utiliser un compte déjà habilité dans `employes`.

<a id="architecture"></a>
## Architecture

~~~mermaid
flowchart TD
  App["RoadAlert · Flutter et Dart"]
  App --> GPS["GPS et photos"]
  App --> Carte["Mapbox · Carte et repères"]
  App --> Services["Client Supabase"]
  Services --> Auth["Auth · Comptes"]
  Services --> Base["PostgreSQL · Dossiers"]
  Services --> Fichiers["Storage · Photos"]
  style App fill:#0D1F3C,color:#FFFFFF,stroke:#0D1F3C
  style Services fill:#FFAB00,color:#0D1F3C,stroke:#FFAB00
~~~

L’accueil charge les dossiers en fonction du rôle. Il transmet la liste complète aux onglets **Alertes** et **Profil**, puis applique la recherche à une copie destinée à la carte. Une recherche de rue laisse ainsi les compteurs du profil inchangés.

<details>
<summary><b>Organisation du code dans lib/</b></summary>

| Fichier | Responsabilité |
|---|---|
| `main.dart` | Démarrage et initialisation des services |
| `login_page.dart`, `signup_page.dart`, `forgot_password.dart` | Connexion, inscription et demande de réinitialisation |
| `home_page.dart` | Navigation, chargement selon le rôle, carte et suivi GPS |
| `new_reclamation_page.dart` | Saisie, localisation, compression et envoi |
| `my_reclamations_page.dart` | Liste, filtres et actualisation |
| `reclamation_detail_sheet.dart` | Détail, photos et changement de statut |
| `profile_page.dart` | Profil, compteurs et déconnexion |
| `reclamation_service.dart` | Échanges avec Supabase |
| `reclamation_utils.dart` | Coordonnées, distances, groupes et dates |
| `reclamation_ui.dart`, `app_colors.dart` | Catégories, libellés, recherche, couleurs et badges |

</details>

<details>
<summary><b>Modèle de données et envoi des photos</b></summary>

Une fiche de `reclamation` possède un numéro propre, `reclamation_nr`. Le champ `user_id` identifie le déclarant. Les champs `traite_par` et `date_traitement` associent une décision à un intervenant et à une date.

Le formulaire valide les données, compresse les photos éventuelles et appelle le service. Celui-ci transmet les images à Storage et enregistre leurs références avec la déclaration dans PostgreSQL. La fiche demande un lien temporaire pour afficher chaque photo.

</details>

<a id="cartographie"></a>
## Cartographie et regroupement

Sur la carte employé, une fiche rejoint le premier groupe de **même catégorie** si elle se trouve à **5 m au plus de son premier point**. La distance à vol d’oiseau est calculée par la formule de Haversine. Chaque déclaration conserve son numéro.

Prenons trois signalements de même catégorie sur une ligne, A à 0 m, B à 4 m et C à 8 m.

| Ordre de lecture | Comparaison | Résultat |
|---|---|---|
| A, B, C | B est à 4 m de A et C à 8 m de A. | Deux repères, **A + B** et **C** |
| B, A, C | A et C sont chacun à 4 m de B. | Un repère, **B + A + C** |

La couleur du repère reprend le statut de la première fiche. Avant une action collective, vérifier les autres fiches du groupe. Des problèmes proches peuvent concerner des équipements différents.

<a id="verification"></a>
## Vérification fonctionnelle

Les scénarios suivants décrivent les résultats attendus sur une base de test. Utiliser deux citoyens A et B et un employé E.

| Essai | Manipulation | Résultat attendu |
|---|---|---|
| Visibilité | A crée une fiche avec une photo. B et E actualisent leurs listes. | E retrouve la fiche. B ne peut accéder ni à la fiche ni à la photo de A. |
| Localisation | Refuser la localisation puis saisir une rue. | La saisie de la rue seule ne suffit pas pour envoyer le dossier. |
| Photos | Ajouter deux images puis tenter d’en joindre une troisième. | Le formulaire conserve au plus deux images. |
| Distance | Comparer deux points de même catégorie à 4,9 m, puis à 5,1 m. | L’employé voit d’abord un repère, puis deux. |
| Mise à jour | E résout une fiche depuis la liste. A actualise son espace. | Seule la fiche ciblée apparaît comme résolue. |
| Traitement collectif | E ouvre un groupe et applique un statut à toutes ses fiches. | Chaque auteur retrouve le nouveau statut sur ses propres déclarations. |

### Dépannage

| Symptôme | Vérification |
|---|---|
| Un refus apparaît dans la liste mais manque sur la carte employé. | Rechercher **Refusée**. La carte masque les refus quand la recherche est vide. |
| Le bouton **+** est absent. | Vérifier le rôle du compte et attendre la fin du chargement. La création est réservée au citoyen. |
| La carte reste vide. | Vérifier le jeton Mapbox, la connexion réseau, les filtres et la validité des coordonnées. |
| Une miniature ne se charge plus. | Réessayer depuis la fiche, puis contrôler le chemin du fichier et les droits du compte dans Storage. |
| Le total du profil dépasse la somme des fiches en cours et résolues. | Le total inclut également les refus. |

## Documentation

- [Dépôt du projet](https://github.com/RedaChinouf/Mobile_Road_Report)
- [Commandes Flutter](https://docs.flutter.dev/reference/flutter-cli) · [Installation de Mapbox pour Flutter](https://docs.mapbox.com/flutter/maps/guides/install/)
- [Supabase avec Flutter](https://supabase.com/docs/guides/getting-started/quickstarts/flutter) · [Sécurité au niveau des lignes](https://supabase.com/docs/guides/database/postgres/row-level-security) · [Stockage des photos](https://supabase.com/docs/guides/storage/buckets/fundamentals)

<a id="equipe"></a>
## Équipe

**Université Mohammed Premier · Faculté des Sciences d’Oujda**  
Développement informatique · Année universitaire 2026–2027

| Réalisation | Encadrement |
|---|---|
| Aymane AZZAOUI · Aymane tabibi · Reda CHINOUF | Pr. Kerkour |
