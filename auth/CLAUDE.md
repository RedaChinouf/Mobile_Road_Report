# Instructions pour Claude

Avant de creer ou modifier un ecran dans ce sous-projet, lire [`README.md`](README.md) pour connaitre la structure, les responsabilites des fichiers et le parcours de navigation existant.

- Ce dossier est une application Flutter autonome. Garder les nouveaux ecrans Dart dans `lib/`; ne pas modifier les fichiers de plateforme generes pour ajouter une page.
- Respecter les widgets, le style et la navigation deja presents. Les routes ne sont pas centralisees : suivre les appels `Navigator` / `MaterialPageRoute` existants.
- Verifier le parcours concerne avant de choisir le point d'entree et les ecrans de destination. `forgot_password.dart` est actuellement un simple marqueur, pas un ecran fonctionnel.
- Reutiliser les couleurs existantes de `signup_page.dart` et eviter les definitions dupliquees ou les imports circulaires.
- Pour tout nouvel ecran, traiter correctement l'etat, les controles de formulaire et les appels asynchrones; liberer les controllers et verifier `mounted` apres les attentes.
- Mettre a jour ou ajouter un test widget pour le comportement ajoute. Lancer `flutter analyze` et `flutter test` depuis ce dossier lorsque l'environnement Flutter est disponible.
- Ne pas ajouter de dependance, de fichier de configuration ou de secret si la fonctionnalite ne l'exige pas.
