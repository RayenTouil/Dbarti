# Architecture de Dbarti

## 1. Vue d'ensemble

Dbarti n'a **pas de serveur permanent**. Le jour, le téléphone parle directement à Firebase. La nuit, des tâches
écrites en TypeScript mettent la base à jour, puis s'arrêtent.

```mermaid
flowchart LR
  subgraph Telephone["Téléphone : application Flutter"]
    E["Écrans"] --> S["5 services"]
    S --> N["Nutritionniste"]
    S --> H[("Copie locale Hive")]
  end
  subgraph Firebase["Firebase, formule gratuite"]
    A["Authentication"]
    F[("Cloud Firestore<br/>+ firestore.rules")]
    L["AI Logic"]
  end
  subgraph Nuit["GitHub Actions, 2 h UTC"]
    T["Tâches Node.js<br/>prix, recettes, ménage, rôles, photos"]
  end
  S -- "HTTPS" --> A
  S -- "HTTPS + jeton" --> F
  S -- "HTTPS" --> L
  L --> G["Gemini"]
  C["carrefour.tn<br/>Wikibooks, Wikimedia"] --> T
  Q["Modèle libre<br/>Groq ou Ollama"] --> T
  T -- "Admin SDK" --> F
```

Pourquoi ce choix : aucun serveur à payer ni à surveiller, le mode hors ligne est fourni par Firestore, et la
sécurité est dans la base, pas dans le téléphone.

## 2. Le frontend (`mobile/`)

| Couche | Dossier | Rôle |
|---|---|---|
| Écrans | `lib/ecrans/` | Un fichier par écran. Un écran appelle un service, jamais la base. |
| Composants, thème | `lib/composants/`, `lib/theme/` | Assiettes, émail, boutons, couleurs, polices |
| Services | `lib/services/` | La logique métier (`ChangeNotifier`, partagés avec `provider`) |
| Modèles | `lib/modeles/` | Les classes du diagramme : calories, prix, quantités |
| Systèmes externes | `lib/externes/` | Interfaces `AgentIA`, `Identite`… et leur version Firebase, Gemini ou locale |
| Données | `lib/donnees/` | Lecture et écriture Firestore, copie Hive |

Les interfaces permettent de tester sans réseau : les tests remplacent Firebase et Gemini par des versions locales.

### Les services : l'API interne de l'application

| Service | Méthodes principales |
|---|---|
| `ServiceAuthentification` | `inscrire`, `connecter`, `restaurerSession`, `reinitialiserMotDePasse`, `supprimerCompte` |
| `ServiceProfil` | `enregistrerEtape`, `finaliserProfil` |
| `ServicePlanning` | `genererSemaine`, `recettesSures`, `raisonDuRefus`, `proposerRemplacements`, `remplacer`, `marquerCuisine` |
| `ServiceCourses` | `genererListe`, `marquerArticle`, `toutRanger`, `acheter` |
| `ServiceFrigo` | `ajouter`, `modifier`, `retirer`, `rangerAchat`, `cuisiner`, `aFinirVite`, `idees` |

## 3. Le backend

### Les documents Firestore

| Chemin | Contenu | Qui lit | Qui écrit |
|---|---|---|---|
| `recettes/{id}` | Titre, étapes, ingrédients, nutriments, photo, source | Tout le monde | Tâches du serveur |
| `ingredients/{id}` | Calories, allergènes, prix de référence | Tout le monde | Tâches du serveur |
| `enseignes/{id}` | Nom, site, adresse | Tout le monde | Tâches du serveur |
| `catalogues/{enseigne}/produits/{ref}` | Produits et prix reliés à un ingrédient | Tout le monde | Tâches du serveur |
| `utilisateurs/{uid}` | Compte et profil | Ce compte | Ce compte |
| `utilisateurs/{uid}/donnees/{boite}` | `plannings`, `listes`, `achats`, `frigo` | Ce compte | Ce compte |

Les règles sont dans [`firestore.rules`](../firestore.rules). Google les vérifie à chaque requête : même une application
modifiée ne peut pas lire un autre compte.

### Les tâches (`serveur/`)

| Commande | Ce qu'elle fait |
|---|---|
| `npm run prix` | Lit les rayons d'aliments de carrefour.tn, relie un produit à un ingrédient, publie les prix qui changent |
| `npm run recettes:du-jour` | Ajoute 5 recettes de Wikibooks, structurées par un modèle libre puis vérifiées |
| `npm run menage` | Calcule les nutriments, retire les doublons |
| `npm run roles` | Plat, entrée, soupe, accompagnement, dessert ou petit-déjeuner |
| `npm run photos` | Cherche des photos libres et garde l'auteur et la licence |
| `npm run preuve` | Montre la base en direct (lecture seule, sans clé secrète) |

## 4. La communication

| Geste | Code Dart | Requête | Document |
|---|---|---|---|
| Créer un compte | `ServiceAuthentification.inscrire()` | `accounts:signUp`, puis écriture | `utilisateurs/{uid}` |
| Ouvrir l'application | `SourceSynchronisee.charger()` | Lecture de ce qui a changé (`majLe`) | `recettes`, `ingredients`, `catalogues` |
| Préparer ma semaine | `ServicePlanning.genererSemaine()` | `generateContent`, puis écriture | `donnees/plannings` |
| Cocher un article | `ServiceCourses.marquerArticle()` | Deux écritures | `donnees/frigo`, `donnees/listes` |
| « C'est prêt » | `ServiceFrigo.cuisiner()` | Écriture | `donnees/frigo` |

Tout passe en HTTPS. Pour ses propres données, le téléphone envoie le jeton donné par Firebase Authentication.
Sans réseau, Firestore garde l'écriture et l'envoie plus tard.

## 5. La semaine : l'IA propose, le code vérifie

1. **Filtrer** : allergies, aliments refusés, régime, appareils. Une recette dont un ingrédient n'a pas été relu par une
   personne n'est jamais proposée à une famille allergique.
2. **Proposer** : Gemini choisit parmi les recettes restantes. Il ne reçoit ni le nom, ni l'e-mail, ni les allergies.
   S'il ne répond pas, le code tire une semaine de départ.
3. **Noter et améliorer** (`services/nutritionniste.dart`) : chaque défaut ajoute des points (calories, protéines, plats
   répétés, budget dépassé, aliment du frigo perdu). Un recuit simulé essaie 14 000 changements.
4. **Revérifier** chaque repas avant de l'afficher.

Le budget compte des **paquets entiers**, comme à la caisse, moins ce qui est déjà au frigo. La liste de courses
utilise le même calcul.

## 6. Tests et livraison

`.github/workflows/build-apk.yml` lance, à chaque envoi : l'analyse, les tests de l'application, les types et les tests du
serveur. Sur `main`, si tout est vert, Shorebird publie un APK (nouvelle `version`) ou une mise à jour (même `version`).

`.github/workflows/collecte-quotidienne.yml` lance les tâches chaque nuit. Les clés sont dans les secrets de GitHub.

## 7. Limites connues

- Peu de produits de Carrefour sont reliés à un ingrédient ; les autres articles sont chiffrés au prix de référence
  et portent la mention « Au marché ».
- Les allergènes de nombreux ingrédients doivent encore être relus par une personne.
- L'application est testée sur Android. Une version iPhone n'a pas été construite.

## 8. Diagrammes

[Cas d'utilisation](diagrammes/v3/cas_utilisation.png) · [Classes](diagrammes/v3/classes.png) ·
[S'authentifier](diagrammes/v3/sequence_1_authentification.png) ·
[Générer la semaine](diagrammes/v3/sequence_2_generer_la_semaine.png) ·
[Courses, frigo, cuisine](diagrammes/v3/sequence_3_courses_frigo_cuisine.png) ·
[Collecte de la nuit](diagrammes/v3/sequence_4_collecte_de_nuit.png)

Ils sont dessinés par `diagrammes/v3/fabriquer.py`. Le diagramme de classes montre les 13 classes principales ; le code a
quelques classes de détail en plus (étapes, adaptations, nutriments).
