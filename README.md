<p align="center">
  <img src="docs/readme/banniere.gif" alt="Dbarti : l'émail cobalt coule, l'assiette du logo arrive en roulant, trois plats se posent" width="100%">
</p>

<p align="center">
  <img src="https://readme-typing-svg.demolab.com?font=Rubik&weight=600&size=22&duration=3000&pause=900&color=2C60C8&center=true&vCenter=true&width=720&lines=Tu+r%C3%A9ponds+%C3%A0+quelques+questions%2C+une+fois;Dbarti+compose+ta+semaine+de+21+repas;Un+vrai+plat+%C3%A0+midi+et+le+soir;Ta+liste+de+courses+en+dinars" alt="Ce que fait Dbarti">
</p>

<p align="center">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-Dart-2C60C8?style=for-the-badge&logo=flutter&logoColor=white">
  <img alt="Android" src="https://img.shields.io/badge/Android-APK-1B7A53?style=for-the-badge&logo=android&logoColor=white">
  <img alt="Langue" src="https://img.shields.io/badge/Interface-Fran%C3%A7ais-D2361E?style=for-the-badge">
  <img alt="Monnaie" src="https://img.shields.io/badge/Prix-Dinar%20tunisien-F2AE33?style=for-the-badge">
</p>

# Dbarti
> « Chnowa dbartek lyoum ? » — Qu'est-ce qu'on mange aujourd'hui ? Dbarti a déjà la réponse.

Dbarti est une application mobile Android, en français, qui prépare les repas de la semaine :

- une **introduction en 6 pages** au premier lancement, chacune dans son émail ;
- un **questionnaire en 6 étapes** (corps, objectif, contraintes, préférences, foyer et budget, équipement) calcule le besoin en calories avec la formule de Mifflin-St Jeor ;
- un **planning de 7 jours** (21 repas) est composé par un agent IA, puis **vérifié par le code** : aucune recette avec un allergène ou un aliment exclu, et une méthode adaptée quand un appareil manque (« Sans mixeur ») ;
- la semaine est faite **comme par un nutritionniste** : les calories et les protéines de l'objectif chaque jour, des repas qui rassasient, au moins 60 % de plats du pays choisi (réglable), et rien qui se répète. Un plat complet reste seul ; un plat léger reçoit une salade, une soupe ou un féculent ;
- chaque **recette** a ses ingrédients, ses étapes, ses valeurs caloriques, des portions ajustables et un **mode cuisine** pas à pas avec minuteur ;
- une recette peut se lire **sans compte** ; la semaine, les courses et le frigo demandent une inscription ;
- la **liste de courses** additionne les 21 repas, associe chaque ingrédient à un produit de l'enseigne et affiche le **total en dinars** (3 décimales) et le reste du budget, en paquets entiers comme à la caisse ;
- les courses se font **en magasin** (itinéraire) ou **en livraison** sur le site de l'enseigne : la liste est copiée, le paiement se fait hors de l'application ;
- **Mon frigo** (5ᵉ onglet) garde ce qu'il y a à la maison, au frigo, au congélateur ou au placard, avec une date « à consommer avant » :
  - cocher un article des courses (ou « J'ai tout acheté ») range les paquets achetés ; la liste n'achète plus que ce qui manque ;
  - la viande, le poisson ou le pain prévus après leur date vont directement au congélateur ;
  - « C'est prêt » en mode cuisine sort du frigo ce que le plat a utilisé, et le repas n'est plus sur la liste ;
  - le nutritionniste (et Gemini) placent les aliments pressés avant leur date : un aliment jeté pèse lourd, ce qui est déjà payé allège le budget ;
  - l'accueil prévient de ce qui est « à finir vite », le frigo propose des recettes faites avec ce qu'il y a, et un bilan du mois compte les dinars cuisinés et jetés.

Les comptes et les données passent par **Firebase** (Authentication et Firestore, projet `dbari-8eb19`) : le même compte marche sur plusieurs téléphones, et une copie reste sur le téléphone pour le mode hors ligne. Plus de 800 recettes de 97 pays, dont 80 tunisiennes, avec leurs photos libres. Les recettes et les prix lus chez Carrefour sont mis à jour chaque nuit, gratuitement (voir [serveur/README.md](serveur/README.md)).

Le style **Glaçure** vient de la poterie émaillée de Nabeul : un émail qui coule du haut de l'écran (miel le matin, vert cuivre à midi, cobalt le soir), des assiettes au filet peint, le fond blanc émail, les titres en Bagel Fat One et le texte en Rubik.


## 🧭 L'introduction

<p align="center">
  <img src="docs/readme/intro.png" alt="Les six pages de l'introduction : bienvenue, qui mange à ta table, la semaine, les allergies, la cuisine pas à pas, les courses en dinars" width="100%">
</p>

## 📱 Démonstration

<p align="center">
  <img src="docs/readme/demo.gif" alt="Une semaine avec Dbarti : introduction, semaine, recette, cuisine, courses, frigo" width="260">
</p>

## Captures

Écrans dessinés par Flutter en 360 × 800 dp avec les vraies recettes et les vrais prix en ligne, pour la famille de Sonia (Sfax, 4 personnes, 260 DT par semaine chez Carrefour, sans four ni mixeur).

Les cinq onglets :

| Recettes | Semaine | Courses | Frigo | Profil |
|---|---|---|---|---|
| ![Recettes](docs/captures/19_recettes.png) | ![Semaine](docs/captures/12_aujourdhui.png) | ![Courses](docs/captures/16_courses.png) | ![Frigo](docs/captures/20_frigo.png) | ![Profil](docs/captures/18_profil.png) |

Du questionnaire à l'assiette :

| Bienvenue | Questionnaire | Besoin en calories | La semaine se remplit | Les 7 jours |
|---|---|---|---|---|
| ![Bienvenue](docs/captures/01_bienvenue.png) | ![Questionnaire](docs/captures/06_contraintes.png) | ![Besoin en calories](docs/captures/11_besoin.png) | ![La semaine se remplit](docs/captures/12g_generation.png) | ![Les 7 jours](docs/captures/12s_semaine.png) |

| Changer un plat | Recette | Mode cuisine | Faire ses courses | Un aliment du frigo |
|---|---|---|---|---|
| ![Changer un plat](docs/captures/13_remplacer.png) | ![Recette](docs/captures/14_recette.png) | ![Mode cuisine](docs/captures/15_cuisine.png) | ![Faire ses courses](docs/captures/17_achat.png) | ![Un aliment du frigo](docs/captures/20a_frigo_aliment.png) |

## Installer l'APK

1. Onglet [Actions](../../actions/workflows/build-apk.yml), dernière exécution qui a un artefact **Dbarti-apk** (un fichier zip qui contient `Dbarti.apk`). Une exécution sans artefact a envoyé une mise à jour aux téléphones : il n'y a rien à installer.
2. Sur le téléphone Android (7.0 ou plus récent), ouvrez `Dbarti.apk` et autorisez l'installation depuis cette source si Android le demande.
3. Lancez **Dbarti** : l'introduction s'ouvre, puis « Créer un compte ».

**Une seule installation suffit.** Ensuite, [Shorebird](https://shorebird.dev) (offre gratuite) apporte les nouveautés : à l'ouverture, l'application télécharge la mise à jour en arrière-plan, et elle s'applique au lancement suivant. Un nouvel APK reste nécessaire quand une image ou une donnée embarquée, un module Android ou Flutter change : on augmente alors `version` dans `mobile/pubspec.yaml`.

L'APK est signé avec la clé de debug : il convient pour une démonstration, pas pour une publication sur un store. Cette clé change à chaque APK : désinstallez l'ancienne version avant d'en installer une nouvelle.

## Frontend : installer et lancer

Il faut Flutter 3.47.9 (canal stable), JDK 17, le SDK Android, et un téléphone (Android 7.0 ou plus) ou un émulateur.
Aucune clé n'est à ajouter : la configuration publique de Firebase est dans le projet.

```bash
git clone https://github.com/RayenTouil/Dbarti.git
cd Dbarti/mobile
flutter pub get
flutter run                     # sur un téléphone branché en USB ou un émulateur
```

Vérifier et construire, toujours dans `mobile/` :

```bash
flutter analyze                 # analyse statique
flutter test                    # tests unitaires et tests de widget
flutter build apk --release     # APK dans build/app/outputs/flutter-apk/app-release.apk
```

## Backend : installer et lancer

Le backend, ce sont Firebase (Authentication, Firestore et ses règles, AI Logic) et les tâches de `serveur/`. Firebase
tourne déjà en ligne : il n'y a **rien à démarrer** pour utiliser l'application. Il faut Node.js 22 pour les tâches.

```bash
cd Dbarti/serveur
npm ci
npm run verifier                # types TypeScript et tests, sans réseau ni clé
npm run preuve                  # interroge la vraie base, en lecture seule, sans clé secrète
```

`npm run preuve` montre une lecture publique acceptée (200) et une lecture des comptes refusée par les règles de sécurité (403).
Avec un compte de démonstration dans `DBARTI_DEMO_EMAIL` et `DBARTI_DEMO_MDP`, il suit aussi le frigo en direct :
un article coché sur le téléphone apparaît dans le terminal.

Les tâches qui **écrivent** dans la base (`npm run prix`, `npm run recettes:du-jour`…) demandent un compte de service
Firebase, qui n'est jamais dans le dépôt. GitHub Actions les lance chaque nuit. Détails : [serveur/README.md](serveur/README.md).

### Agent IA (gratuit)

Tout est gratuit : Firebase formule **Spark**, aucune Cloud Function, aucune clé payante.

- **La semaine** : Gemini par **Firebase AI Logic**, offre gratuite (aucune clé dans l'application).
  Le code garde d'abord les recettes permises ; Gemini choisit parmi elles, sans recevoir le nom, l'e-mail
  ni les allergies ; le téléphone revérifie chaque plat. Si Gemini ne répond pas (limite gratuite, pas d'Internet),
  le code compose la semaine.
- **Les recettes et les prix** : chaque nuit, GitHub Actions lit carrefour.tn, ajoute 5 recettes avec un modèle libre
  (Groq gratuit, ou Ollama sans compte), écrit le rôle de chaque recette (plat, accompagnement, entrée…) et cherche
  les photos libres sur Wikimedia Commons, que l'IA regarde avant de les garder. Les doublons sont retirés.
  L'application les relit à l'ouverture, sans réinstaller l'APK. Voir [serveur/README.md](serveur/README.md).

## Architecture

Le schéma complet, les documents Firestore, les API et la communication entre le téléphone et le backend sont dans [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

```
mobile/          application Flutter
serveur/         tâches de la nuit (TypeScript)
docs/            architecture, diagrammes UML, captures
firestore.rules  règles de sécurité de la base

mobile/lib/
├─ modeles/      classes métier et énumérations du diagramme, avec Frigo (Mon frigo)
├─ services/     5 contrôleurs : ServiceAuthentification, ServiceProfil, ServicePlanning, ServiceCourses, ServiceFrigo
├─ externes/     systèmes externes (classes abstraites) : AgentIA, ServiceLivraisonEnseigne, OutilCollecte ; et Identite (Firebase)
├─ donnees/      BaseDeDonnees (Firestore + copie Hive), synchronisation des recettes et des prix
├─ ecrans/       un fichier par écran (00 introduction, 01 à 20, 02E, 17D), numéro en commentaire
├─ composants/   éléments réutilisés : assiettes et vignettes, coulée d'émail, logo, mouvements, boutons
├─ theme/        charte Glaçure : émaux (miel, vert cuivre, cobalt, piment), Bagel Fat One et Rubik
└─ main.dart
mobile/assets/donnees/  recettes, ingrédients, enseignes, catalogues (avec dateMiseAJour), agent IA, collecte simulée
```

| UML | Dart |
|---|---|
| classe | `class` |
| énumération | `enum` (valeurs en camelCase : `MICRO_ONDES` → `microOndes`) |
| «système externe» | `abstract class` + une implémentation locale |
| «contrôleur» | service `ChangeNotifier` (gestion d'état avec `provider`) |
| composition (◆) | liste possédée par l'objet (`PlanningSemaine` : exactement 21 `Repas`, vérifié) |
| association | référence vers l'autre objet |
| « − » privé | membre préfixé par `_` |

**Diagrammes** :
[cas d'utilisation](docs/diagrammes/v3/cas_utilisation.png) ·
[classes](docs/diagrammes/v3/classes.png) ·
[s'authentifier](docs/diagrammes/v3/sequence_1_authentification.png) ·
[générer la semaine](docs/diagrammes/v3/sequence_2_generer_la_semaine.png) ·
[courses, frigo, cuisine](docs/diagrammes/v3/sequence_3_courses_frigo_cuisine.png) ·
[collecte de la nuit](docs/diagrammes/v3/sequence_4_collecte_de_nuit.png)

### Principes

- **L'IA propose, le code vérifie.** L'agent compose les menus ; `ServicePlanning` retire toute recette qui contient un allergène, un aliment exclu ou qui ne respecte pas le régime, et la remplace. S'il manque un appareil sans méthode de remplacement, la recette est retirée.
- **Mot de passe** : confié à Firebase Authentication, jamais enregistré avec le compte. Mot de passe oublié : lien par e-mail.
- **Données** : les règles Firestore (`firestore.rules`) ne laissent lire un compte qu'à lui-même ; recettes et prix sont en lecture seule.
- **Un nutritionniste, pas une semaine type** (`services/nutritionniste.dart`) : chaque semaine possible reçoit une note (énergie et protéines du jour, satiété de chaque repas, fibres, part du pays, variété des plats, des viandes et des féculents, goûts, temps, budget) et la recherche garde la meilleure. La proposition de Gemini est le point de départ ; le code ne change que ce qui s'éloigne des besoins. « Prendre du muscle » : 1,8 g de protéines par kg et +250 kcal ; « perdre du poids » : 1,6 g par kg et −400 kcal. Le cœur d'une recette et les plats remplacés apprennent les goûts. Porc et alcool ne sont jamais mis d'office.
- **Catalogue** : les prix de Carrefour sont lus chaque nuit sur carrefour.tn par le serveur et publiés dans Firestore ; l'application garde la dernière copie pour le mode hors ligne.
- **Ergonomie** : les 8 critères de Bastien et Scapin (guidage, charge de travail, contrôle explicite, adaptabilité, gestion des erreurs, homogénéité, signifiance des codes, compatibilité), cinq onglets fixes, un seul bouton principal par écran, cibles tactiles d'au moins 48 dp.

### Le code et le diagramme

Les noms sont les mêmes. Le diagramme montre les 13 classes principales ; le code ajoute des classes de détail
(`EtapeRecette`, `Adaptation`, `Nutriments`, `Achat`) et les méthodes de lecture et d'écriture JSON.
Les anciens plans et diagrammes sont dans [docs/archives](docs/archives/README.md).

## Tests

Dans `mobile/`, `flutter test` lance 333 tests (ceux qui dessinent les captures et le logo sont ignorés par défaut). Dans `serveur/`, `npm run verifier` en lance 107. Les principaux fichiers :

- `profil_test.dart` : `calculerBesoin()` (2 090 kcal pour le persona), facteurs d'activité, macros, limites du poids (30 à 250 kg), valeurs par défaut de l'étape Préférences ;
- `planning_test.dart` : 21 repas exactement, filtre des allergènes (arachides) et des exclusions, adaptation « Sans mixeur », recette au four retirée, coût de 85,400 DT pour un budget de 90 DT, dépassement du budget, agent en panne (l'ancien planning reste), remplacement d'un repas ;
- `nutritionniste_test.dart` : calories et protéines de chaque jour selon l'objectif, 60 % de plats du pays, aucun plat principal deux fois, deux semaines différentes, goûts appris, proposition de l'IA gardée ou corrigée, taille des assiettes ;
- `courses_test.dart` : agrégation des quantités, l'huile d'olive chiffrée au prix de référence (« au marché »), total de 85,400 DT et reste de 4,600 DT, « déjà à la maison », collecte, achat en livraison ou en magasin, unités mélangées (pièces et grammes), paquet le moins cher pour le besoin ;
- `intro_test.dart` : les six pages, « Passer » et « Commencer », animations réduites et texte agrandi ;
- `ton_test.dart` : aucun message qui doute (« prix estimé », « indicatif », « démonstration ») dans les écrans ;
- `authentification_test.dart` : connexion, formats, suppression du compte ;
- `frigo_test.dart` : cocher range le paquet acheté, poisson au congélateur, la liste n'achète que le manque, un lot ne sert qu'avant sa date, « J'ai tout acheté », cuisiner vide le frigo et retire le repas de la liste, bilan du mois, dates de conservation, le nutritionniste cuisine le poulet pressé, consigne de Gemini, ajout depuis l'onglet ;
- `parcours_test.dart` (widgets) : introduction → inscription → questionnaire → analyse → profil → planning, puis liste de courses.

La CI (`.github/workflows/build-apk.yml`) lance `flutter analyze`, `flutter test` et les tests du serveur. Sur `main`, si tout est vert, Shorebird publie un APK (nouvelle `version`) ou une mise à jour (même `version`) ; si l'application n'a pas changé, rien n'est envoyé. La clé est dans le secret GitHub `SHOREBIRD_TOKEN`.

## Régénérer les images de ce README

Dans `mobile/` (les captures ont besoin d'Internet une fois, pour les recettes et les photos) :

```bash
python outils/donnees_en_ligne.py
flutter test --dart-define=CAPTURES=true --update-goldens test/captures_test.dart
flutter test --dart-define=README=true --update-goldens test/readme_test.dart
flutter test --dart-define=LOGO=true --update-goldens test/logo_test.dart
bash ../docs/readme/fabriquer.sh      # ImageMagick 7
```

## Crédits

Photos des plats et des ingrédients : Wikimedia Commons (CC0, CC BY, CC BY-SA). Polices : Bagel Fat One et Rubik (SIL Open Font License). Icônes : Lucide (ISC). Le détail des sources et des licences est dans [CREDITS.md](CREDITS.md).

Projet pédagogique de développement mobile.

## 👥 L'équipe

<p align="center">
  <img src="docs/readme/equipe.png" alt="L'équipe Dbarti : Youssef Kobbi, Yassine Affes, Mohamed Amine Chakroun, Ghada Hajjem, Rayen Touil" width="100%">
</p>
