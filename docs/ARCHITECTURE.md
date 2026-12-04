# Dbarti v2 : architecture

Ce document dit comment Dbarti v2 sera construite. Il est écrit avant le code.

**Référence** : le diagramme de classes et les 7 séquences de `Dbarti_Semaine4_Presentation_v2.pdf` (3 décembre 2026).
L'archive `Dbarti_Semaine4_Diagrammes.zip` (26 novembre) est l'ancienne version : elle n'est plus utilisée.

## 1. Vue d'ensemble

```mermaid
flowchart LR
  M["Application Flutter<br/>(téléphone Android)"] -- "HTTPS, JSON" --> A["API FastAPI"]
  A --> P[("PostgreSQL 16<br/>données")]
  A --> R[("Redis<br/>cache, limites de débit")]
  A -- "clé gardée sur le serveur" --> C["API Claude"]
  A --> O["OpenStreetMap Overpass<br/>restaurants, marchés"]
  M --> T["Tuiles OpenStreetMap<br/>fond de carte"]
  F["Fichiers CSV / JSON<br/>des enseignes"] -- "chaque nuit" --> A
```

- Le téléphone affiche et garde une copie hors ligne. Il ne décide jamais si une recette est sûre.
- Le serveur calcule, vérifie et enregistre. Lui seul connaît la clé Claude.
- **L'IA propose, le code vérifie** : rien n'est enregistré sans passer par `verifierRecette()`.

## 2. Le dépôt

```
mobile/    l'application Flutter (déplacée avec git mv, l'historique est gardé)
backend/   l'API Python
docs/      architecture, charte, diagrammes, images du README
.github/   tests et livraisons automatiques
```

```
backend/app/
├─ api/        les routes HTTP, sans règle métier
├─ services/   ServiceAuthentification, ServiceProfil, ServicePlanning, ServiceCourses
├─ modeles/    les 12 classes du diagramme
├─ depots/     lecture et écriture en base
├─ externes/   AgentIA, ServiceLivraisonEnseigne, OutilCollecte, prompts/
├─ schemas/    formes des requêtes et réponses (Pydantic)
└─ noyau/      configuration, sécurité, journaux, erreurs

mobile/lib/
├─ core/             configuration, thème, réseau
├─ modeles/          mêmes formes que les schémas Pydantic
├─ depots/           appels à l'API et cache hors ligne
└─ fonctionnalites/<fonction>/   ecrans/, widgets/, etat/
```

## 3. Les 12 classes

Utilisateur, ProfilNutritionnel, PlanningSemaine, Repas, Recette, Ingredient, EtapeRecette, ListeCourses, Achat, Produit, Catalogue, Enseigne.

Les noms des classes, attributs et opérations sont **exactement** ceux du diagramme v2. Les 4 anciennes classes Adaptation, LigneIngredient, Equipement et ArticleCourse disparaissent.

Le diagramme ne dit pas tout ce qu'une base de données doit stocker. Voici les seuls ajouts :

| Ajout | Pourquoi |
|---|---|
| Table technique `recette_ingredient` (quantité, unité) | savoir combien de chaque ingrédient il faut |
| Table technique `liste_produit` (quantité) | savoir combien de paquets acheter |
| `ProfilNutritionnel.cuisinesPreferees` | réponse de l'étape 4 |
| `ProfilNutritionnel` : protéines, glucides, lipides | résultat de `calculerMacros()`, qui ne renvoie rien |
| `Recette` : portions, cuisine, types de repas, macros | filtres et fiche recette |
| `Ingredient` : macros pour 100 g | valeurs Ciqual |
| `Produit.codeIngredient` (simple texte) | `rechercherProduit()`, sans nouvelle association, donc sans boucle |
| `Repas.id` | adresse `/repas/{rid}` de l'API |
| Tables `jeton_rafraichissement`, `code_reinitialisation`, `tache`, `usage_ia` | connexion, mot de passe oublié, suivi des tâches, coût de l'IA |

### Listes de valeurs

| Liste | Diagramme v2 | Ajouts prévus | Raison |
|---|---|---|---|
| Objectif | EQUILIBRE, PERTE_DE_POIDS, PRISE_DE_MUSCLE, GLYCEMIE | PRISE_DE_POIDS, RENFORCEMENT, SPORT | 7 modes demandés par la mission |
| Allergene | 6 valeurs | FRUITS_A_COQUE, SESAME | sécurité : ils existent déjà dans l'application |
| TypeEquipement | 5 valeurs | CASSEROLE, POELE, ROBOT_CUISEUR, COCOTTE_MINUTE | l'écran 09 du prototype en montre 9 |

Ces ajouts ont été acceptés le 3 décembre 2026.

## 4. Les 7 séquences

| Séquence | Écrans | Route principale | Service |
|---|---|---|---|
| 1 Accéder à Dbarti | 01, 02, 02E, 03 | `GET /recettes`, `POST /auth/inscription`, `POST /auth/connexion` | ServiceAuthentification |
| 2 Questionnaire | 04 à 11 | `POST /profil/etapes/{n}`, `GET /profil/besoin` | ServiceProfil |
| 3 Générer le planning | 12 | `POST /plannings` | ServicePlanning, AgentIA |
| 4 Remplacer un repas | 13 | `POST …/propositions`, `PUT …/repas/{rid}` | ServicePlanning, AgentIA |
| 5 Liste de courses | 16 | `POST /listes`, `PATCH …/produits/{pid}` | ServiceCourses |
| 6 Faire ses courses | 17, 17D | `POST /listes/{id}/achats` | ServiceCourses, ServiceLivraisonEnseigne |
| 7 Mettre à jour les prix | aucun | tâche de nuit | OutilCollecte |

**Séquence 1** : sans compte, on consulte seulement les recettes. Toute génération ouvre « Créez un compte pour continuer ». L'action demandée est gardée, puis reprise après l'inscription.

**Séquence 7** : le diagramme parle du « site de l'enseigne ». Ici, l'outil lit un fichier fourni par le partenaire. Il ne lit jamais les pages du site.

## 5. Les routes `/api/v1`

« Public » : sans compte. « Compte » : jeton obligatoire.

| Méthode et chemin | Accès | Rôle |
|---|---|---|
| POST /auth/inscription, /auth/connexion, /auth/rafraichir | public | ouvrir ou prolonger une session |
| POST /auth/deconnexion | compte | fermer la session |
| POST /auth/mot-de-passe-oublie, /auth/reinitialiser | public | nouveau mot de passe par code e-mail |
| GET /moi/export, DELETE /moi | compte | exporter ou effacer ses données |
| GET, PUT /profil ; POST /profil/etapes/{n} ; GET /profil/besoin | compte | questionnaire et calories |
| GET /recettes, /recettes/{id}, /ingredients, /enseignes | public | consulter |
| POST /recettes/{id}/reecrire ; POST /recettes/avec-ce-que-jai | compte | IA, réponse 202 |
| POST /plannings | compte | IA, réponse 202 |
| GET /plannings/courant | compte | dernier planning |
| POST /plannings/{id}/repas/{rid}/propositions | compte | IA, réponse 202 |
| PUT /plannings/{id}/repas/{rid} | compte | choisir une recette |
| POST /listes ; GET /listes/{id} | compte | liste de courses |
| PATCH /listes/{id}/produits/{pid} | compte | déjà à la maison |
| POST /listes/{id}/achats | compte | magasin ou livraison |
| GET /lieux?type=&lat=&lon= | public | restaurants et marchés |
| GET /taches/{id} | compte | suivre une génération |
| GET /sante | public | l'API répond-elle ? |

- **Réponse 202** : « c'est en cours ». Le téléphone demande ensuite `/taches/{id}` toutes les 2 secondes.
- **Erreurs** : format RFC 7807, message en français.
- Un utilisateur ne peut lire que ses propres plannings, listes et tâches.

## 6. L'agent IA

### Modèles (vérifiés le 3 décembre 2026 sur platform.claude.com)

| Tâche | Modèle | Prix par million de tokens (entrée / sortie) |
|---|---|---|
| Planning, remplacements | `claude-sonnet-5-5` | 2 $ / 10 $ |
| Réécriture, adaptation, « avec ce que j'ai » | `claude-haiku-5-5` | 0,10 $ / 0,50 $ (jusqu'à 100 000 tokens d'entrée) |

Les noms sont dans la configuration : `MODELE_PLANNING`, `MODELE_COURT`.

### La boucle

1. Le code envoie le profil **sans nom, sans e-mail, sans identifiant**.
2. Claude appelle les outils : `rechercher_recettes`, `verifier_recette`, `calculer_kcal_jour`, `calculer_cout`, `equipements_manquants`.
3. Claude rend un JSON. Pydantic vérifie sa forme : 21 repas, des recettes de la base uniquement.
4. Le code vérifie **de nouveau** chaque recette et remplace celles qui sont refusées.
5. Le planning est enregistré.

Limites : 10 tours, 60 secondes, un quota par utilisateur et par jour.

- `verifier_recette` utilise le profil enregistré en base. L'agent ne peut pas fournir un autre profil.
- Sonnet 5.5 refuse l'appel d'outil forcé : le code utilise le choix automatique, des schémas stricts, puis contrôle qu'un résultat est bien là.
- Les textes de l'utilisateur sont placés dans un bloc de données. Une phrase comme « ignore les règles » ne change rien, car le filtre est dans le code.
- Les modèles de secours côté serveur d'Anthropic ne sont pas activés : un modèle plus cher pourrait répondre. En cas de refus, l'application propose « Réessayer ».

### Quand l'IA ne peut pas répondre

| Situation | Résultat |
|---|---|
| Pas de clé | `AgentIALocal` compose le planning, mention « composé sans IA » |
| API injoignable ou saturée | `AgentIALocal`, même mention |
| Plus de 60 s, refus ou réponse inutilisable | échec, bouton « Réessayer », ancien planning gardé |
| Aucune recette compatible | message qui nomme la contrainte à assouplir |

### Coût estimé d'un planning

Environ **0,10 à 0,15 $** : 25 000 tokens nouveaux, 80 000 relus dans le cache, 6 000 en sortie. C'est un calcul, pas une mesure. La vraie valeur sera lue dans la table `usage_ia`.

## 7. Règles de santé

- `calculerBesoin()` : Mifflin-St Jeor × activité, arrondi à 10 kcal, puis ajusté selon l'objectif. Yasmine = 2 090 kcal.
- **Pas de plancher de calories ni de blocage selon l'âge** (décision du 3 décembre 2026).
- Un avertissement **non bloquant** « parlez-en à votre médecin » s'affiche si le besoin calculé est très bas (moins de 1 200 kcal pour une femme, 1 500 pour un homme), ou si une personne de moins de 18 ans choisit la perte de poids. Il ne change pas le calcul.
- Objectif glycémie : « parlez-en à votre médecin ».
- Rappel partout où l'IA parle : « Dbarti ne remplace pas un médecin ou un nutritionniste ».
- Le consentement dit clairement que les contraintes alimentaires, sans l'identité, sont envoyées à un service d'IA.

## 8. Sécurité et journaux

- Mots de passe : argon2. Jeton d'accès : 15 minutes. Jeton de rafraîchissement : 30 jours, remplacé à chaque usage, gardé haché. Un jeton volé puis réutilisé ferme toute la session.
- Limites de débit sur la connexion, le mot de passe oublié et l'IA.
- Journaux JSON : route, durée, statut, identifiant de requête, utilisateur pseudonymisé. Jamais de corps de requête.
- Un test parcourt les journaux et échoue s'il trouve un e-mail, un jeton ou une donnée de santé.
- `allowBackup` désactivé sur Android ; jetons dans `flutter_secure_storage`.

## 9. Bugs de la version 1.1.0 à ne pas refaire

Chacun aura son test.

1. Ajouter une allergie rend l'ancien planning **invalide** : il est signalé et doit être régénéré.
2. Changer le foyer ou le budget met à jour la liste et l'alerte.
3. Le menu suit la cible de calories, l'objectif, le budget, le temps et les cuisines.
4. Une adaptation ne propose jamais un appareil absent.
5. Les calories d'une recette sont **calculées** depuis ses ingrédients.
6. Le minuteur continue quand on change d'étape.
7. Aucun débordement en 320 dp ni avec un texte à 200 %.
8. Aucun plantage si le téléphone ne peut pas ouvrir un lien.
9. Chaque régime et chaque allergie seule permet une semaine complète.

## 10. Données

- 150 recettes écrites pour Dbarti (22 aujourd'hui).
- Valeurs nutritionnelles : table Ciqual de l'ANSES, source et version citées dans le fichier.
- 3 enseignes marquées « démo », prix inventés.
- La semaine de Yasmine (55,830 DT, reste 4,170 DT) devient un jeu de test fixe.

## 11. Tests

| Quoi | Où |
|---|---|
| Règles, services, agent (faux client Claude) | sur le PC, avec SQLite et un faux Redis |
| PostgreSQL 16, Redis, `docker compose up`, image Docker | dans GitHub Actions |
| Application : analyse, tests, APK | sur le PC et dans GitHub Actions |
| Contrat : modèles Dart = fichier OpenAPI | dans GitHub Actions |

## 12. Étapes et commits

1. Monodépôt : `git mv` vers `mobile/`, diagrammes v2 dans `docs/`
2. Backend : modèles, base, comptes, profil
3. Backend : recettes, plannings, courses, lieux
4. Données de démonstration
5. Agent IA et AgentIALocal
6. Mobile : socle (thème, réseau, navigation, cache)
7. Mobile : écrans
8. Logo et identité
9. CI et Docker
10. README, captures, pull request
11. Déploiement Render (arrêt : compte à créer par Rayen)

## 13. Limites connues

- **Render gratuit** : l'API s'endort après 15 minutes (environ 1 minute de réveil) ; la base expire après 30 jours, puis est effacée 14 jours plus tard.
- **Render gratuit** bloque l'envoi d'e-mails par SMTP : le mot de passe oublié demande un fournisseur d'e-mail par HTTP.
- **Overpass public** n'est pas fait pour servir d'infrastructure à une application à grand public : réponses gardées 24 h en cache, suffisant pour une démo.
- **Ciqual** : le site de l'ANSES était en maintenance le 3 décembre 2026.
