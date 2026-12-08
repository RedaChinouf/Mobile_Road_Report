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
│   └── home_page.dart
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
| `lib/signup_page.dart` | Inscription. Contient aussi les couleurs partagees `darkBlue`, `amber`, `fieldBackground` et `fieldBorder`. |
| `lib/forgot_password.dart` | Emplacement prevu pour l'ecran de mot de passe oublie ; le fichier ne contient actuellement qu'un marqueur « Coming Soon ». |
| `lib/home_page.dart` | Ecran apres connexion : carte Mapbox et deconnexion Supabase. |
| `test/widget_test.dart` | Test widget existant de validation du formulaire d'inscription vide. |
| `pubspec.yaml` | Dependances Flutter et declaration des ressources, notamment `assets/images/logo.png`. |
| `analysis_options.yaml` | Regles d'analyse Dart/Flutter du sous-projet. |

## Parcours actuel

1. `main.dart` initialise les services et verifie la session et la preference de connexion.
2. `LoginPage` permet de se connecter et d'ouvrir `SignUpPage`.
3. Apres une connexion ou une inscription reussie, l'application ouvre `HomePage`.
4. `HomePage` permet de se deconnecter et de revenir a `LoginPage`.

La navigation utilise actuellement `Navigator` avec `MaterialPageRoute`; il n'y a pas de fichier central de routes.

## Ajouter un nouvel ecran

1. Creer un fichier dedie sous `lib/`, avec un nom en `snake_case`, par exemple `lib/profile_page.dart`.
2. Declarer un widget public nomme `ProfilePage`. Utiliser `StatelessWidget` si l'ecran n'a pas d'etat local, sinon `StatefulWidget`.
3. Importer l'ecran la ou il est ouvert, puis utiliser le meme style de navigation que les ecrans existants (`Navigator.push` / `Navigator.pushReplacement` avec `MaterialPageRoute`).
4. Reutiliser les couleurs existantes (`darkBlue`, `amber`, `fieldBackground`, `fieldBorder`) sans les red declarer. Elles sont actuellement definies dans `signup_page.dart`; eviter de creer des imports circulaires.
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
