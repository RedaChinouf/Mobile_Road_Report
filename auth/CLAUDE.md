# Instructions pour Claude

Avant de creer ou modifier un ecran dans ce sous-projet, lire [`README.md`](README.md) pour connaitre la structure, les responsabilites des fichiers et le parcours de navigation existant.

- Ce dossier est une application Flutter autonome. Garder les nouveaux ecrans Dart dans `lib/`; ne pas modifier les fichiers de plateforme generes pour ajouter une page.
- Respecter les widgets, le style et la navigation deja presents. Les routes ne sont pas centralisees : suivre les appels `Navigator` / `MaterialPageRoute` existants.
- Verifier le parcours concerne avant de choisir le point d'entree et les ecrans de destination. `forgot_password.dart` est un formulaire fonctionnel ouvert depuis `login_page.dart`.
- Reutiliser les couleurs partagees (`darkBlue`, `amber`, `fieldBackground`, `fieldBorder`) definies dans `app_colors.dart`; eviter les definitions dupliquees et les imports circulaires.
- Pour tout nouvel ecran, traiter correctement l'etat, les controles de formulaire et les appels asynchrones; liberer les controllers et verifier `mounted` apres les attentes.
- Mettre a jour ou ajouter un test widget pour le comportement ajoute. Lancer `flutter analyze` et `flutter test` depuis ce dossier lorsque l'environnement Flutter est disponible.
- Respecter les comportements existants des reclamations : filtre par danger pour les employes, filtre par statut pour les citoyens, et centrage initial de la carte sur le plus ancien signalement non resolu disponible.
- Ne pas ajouter de dependance, de fichier de configuration ou de secret si la fonctionnalite ne l'exige pas.
