# auth

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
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

**Remarque :** vérifier que le fichier `.env` est présent à l'emplacement attendu et qu'il contient les paramètres nécessaires au lancement. Ne pas publier ce fichier s'il contient des clés ou des informations confidentielles.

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
