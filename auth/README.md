# Application `auth`

Cette application Flutter contient le flux d'authentification et l'ecran d'accueil de RoadAlert. C'est un sous-projet independant du dossier parent : executez les commandes Flutter depuis `auth/`.

## Structure utile

```text
auth/
├── assets/
│   └── images/
│       ├── logo.png
│       └── splash_bg.png
├── lib/
│   ├── main.dart
│   ├── login_page.dart
│   ├── signup_page.dart
│   ├── forgot_password.dart
│   ├── home_page.dart
│   ├── my_reclamations_page.dart
│   ├── profile_page.dart
│   ├── reclamation_detail_sheet.dart
│   ├── reclamation_service.dart
│   ├── reclamation_ui.dart
│   └── app_colors.dart
├── test/
│   └── widget_test.dart
├── pubspec.yaml
└── analysis_options.yaml
```

Les dossiers `android/`, `ios/`, `linux/`, `macos/`, `web/` et `windows/` contiennent les projets de plateforme Flutter. Ne les modifiez pas pour ajouter un ecran Dart. `build/` et `.dart_tool/` sont des fichiers generes, pas du code source a modifier.

## Role des fichiers

| Fichier | Role actuel |
| --- | --- |
| `lib/main.dart` | Point d'entree : initialise Supabase et Mapbox, lit la preference « Remember me » et choisit entre `LoginPage` et `HomePage`. |
| `lib/login_page.dart` | Connexion, validation des champs, preference de session et navigation vers l'inscription ou l'accueil. |
| `lib/signup_page.dart` | Inscription ; utilise les couleurs partagees de `app_colors.dart`. |
| `lib/forgot_password.dart` | Formulaire fonctionnel de demande d'un lien de reinitialisation Supabase, ouvert depuis l'ecran de connexion. |
| `lib/home_page.dart` | Carte Mapbox, recherche, consultation des signalements, navigation, deconnexion et centrage initial sur le plus ancien signalement non resolu. |
| `lib/my_reclamations_page.dart` | Liste des signalements ; filtre par danger pour les employes et par statut pour les citoyens. |
| `lib/profile_page.dart` | Profil, adresse e-mail, statistiques des signalements et deconnexion. |
| `lib/reclamation_detail_sheet.dart` | Details des signalements, photos et actions de changement de statut pour les employes. |
| `lib/reclamation_service.dart` | Appels Supabase pour l'authentification et la gestion des signalements. |
| `lib/reclamation_ui.dart` | Categories, libelles, badges de statut et helpers d'affichage partages. |
| `lib/app_colors.dart` | Couleurs partagees de l'application. |
| `test/widget_test.dart` | Tests widget pour la validation de l'inscription, le mot de passe oublie et les filtres de signalements selon le role. |
| `pubspec.yaml` | Dependances Flutter et declaration des ressources, notamment `assets/images/logo.png`. |
| `analysis_options.yaml` | Regles d'analyse Dart/Flutter du sous-projet. |

## Parcours actuel

1. `main.dart` initialise les services et verifie la session et la preference de connexion.
2. `LoginPage` permet de se connecter, d'ouvrir `SignUpPage` ou de demander un lien de reinitialisation.
3. Apres une connexion ou une inscription reussie, l'application ouvre `HomePage`.
4. `HomePage` affiche les signalements sur la carte et dans une liste. Les employes filtrent la liste par niveau de danger, les citoyens par statut. La carte se centre a l'ouverture sur le signalement non resolu le plus ancien lorsqu'il y en a un.

La navigation utilise actuellement `Navigator` avec `MaterialPageRoute`; il n'y a pas de fichier central de routes.

## Ajouter un nouvel ecran

1. Creer un fichier dedie sous `lib/`, avec un nom en `snake_case`, par exemple `lib/profile_page.dart`.
2. Declarer un widget public nomme `ProfilePage`. Utiliser `StatelessWidget` si l'ecran n'a pas d'etat local, sinon `StatefulWidget`.
3. Importer l'ecran la ou il est ouvert, puis utiliser le meme style de navigation que les ecrans existants (`Navigator.push` / `Navigator.pushReplacement` avec `MaterialPageRoute`).
4. Reutiliser les couleurs existantes (`darkBlue`, `amber`, `fieldBackground`, `fieldBorder`) depuis `app_colors.dart` sans les redefinir ni creer d'import circulaire.
5. Si un formulaire possede des `TextEditingController`, les liberer dans `dispose()`. Apres un `await`, verifier `mounted` avant de modifier l'interface ou de naviguer.
6. Ajouter ou mettre a jour un test widget dans `test/` pour le comportement introduit.
7. Ajouter toute nouvelle ressource dans `pubspec.yaml`, puis executer `flutter pub get`.

Pour les consignes destinees aux assistants de code, lire aussi [`CLAUDE.md`](CLAUDE.md).

## Verification

Depuis le dossier `auth/` :

```sh
flutter analyze
flutter test
```
