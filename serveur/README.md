# Serveur Dbarti (gratuit)

Pas de serveur à payer : Firebase reste en formule **Spark**, les tâches tournent chaque nuit sur **GitHub Actions**
(gratuit pour un dépôt public), et l'IA est un **modèle libre**.

| Quoi | Commande | Quand |
|---|---|---|
| Envoyer les ingrédients et les recettes (22 de départ + celles du monde) | `npm run semer` | une fois, puis après chaque modification des fichiers |
| Donner une photo libre à chaque ingrédient et à chaque recette | `npm run photos -- --max=2000` | une fois, puis 80 recherches par nuit |
| Lire les prix de carrefour.tn | `npm run prix` | chaque nuit à 2 h UTC (3 h à Tunis) |
| Ajouter 5 recettes du monde (Wikibooks) | `npm run recettes:du-jour` | chaque nuit, après les prix |
| Écrire le rôle de chaque recette (plat, accompagnement, entrée, soupe, dessert, petit-déjeuner) | `npm run roles` | chaque nuit, après les recettes |
| Nutriments, pays d'origine, retrait des doublons et des recettes qui ne sont pas un repas (`retirees.txt`) | `npm run menage` | chaque nuit, avant les rôles |
| Voir la base en direct (lecture seule, sans clé secrète) | `npm run preuve` | pour une démonstration |
| Remplir la base au début (Wikibooks) | `npm run recettes:initiales -- --max=300` | à la main, autant de fois qu'on veut |

## Les recettes du monde (`donnees/monde/`)

Écrites par l'équipe dans un format court, lisible et modifiable sans programmer (voir l'en-tête de
`src/recettes/monde.ts`) : 9 cuisines (dont la tunisienne), plus de 70 pays, 171 petits-déjeuners, 176 végétaliennes,
331 sans gluten. Les calories, les régimes et les allergènes sont calculés par le code depuis
`ingredients.txt`. Les tests vérifient chaque fichier (ingrédient inconnu, calories impossibles, doublon).

**À faire par une personne de l'équipe, une seule fois :** relire les allergènes des ingrédients de
`ingredients.txt` qui n'ont pas de « ✓ » (environ 150 lignes), mettre « ✓ » devant chaque ligne vérifiée,
puis relancer `npm run semer` (ou le bouton « mise en route » de GitHub Actions). Tant qu'un ingrédient n'a
pas de « ✓ », les recettes qui l'utilisent ne sont pas proposées aux familles qui ont une allergie.

**Rôle des recettes.** Un déjeuner ou un dîner a toujours un vrai plat : une salade, une méchouia ou un riz
seul l'accompagnent mais ne font pas le repas. Le rôle est déduit du titre et des calories
(`src/commun/role.ts`) ; quand la règle se trompe, une ligne « Titre exact | rôle » dans
`donnees/monde/roles.txt` la corrige (par exemple « Lablabi | plat »).

La semaine de chaque famille n'est **pas** faite ici : elle est faite dans l'application, avec Gemini gratuit
(Firebase AI Logic), ou par le code si Gemini ne répond pas.

## L'IA libre et gratuite (au choix)

| | Groq | Ollama |
|---|---|---|
| Ce que c'est | Un service qui fait tourner des modèles libres, très vite | Un modèle libre sur l'ordinateur ou sur GitHub Actions |
| Compte | Gratuit, sans carte bancaire ([console.groq.com](https://console.groq.com)) | Aucun |
| Modèle par défaut | `openai/gpt-oss-120b` | `qwen3:4b` |
| Vitesse | Quelques secondes par recette | 1 à 3 minutes par recette (sans carte graphique) |
| Limite | Quota gratuit par jour (il peut changer : voir la console Groq) | Aucune |
| Réglage | `GROQ_API_KEY=...` | `DBARTI_IA=ollama` (et `ollama pull qwen3:4b`) |

Le modèle se change avec `DBARTI_IA_MODELE`. Le code ne dépend que d'une API « compatible OpenAI » :
un autre service gratuit du même type marche aussi.

**Règle de sûreté :** l'IA lit, traduit et propose ; le code décide. Les allergènes d'un nouvel ingrédient
sont ceux de l'IA **plus** ceux trouvés par des mots du nom (« beurre » → lactose). Une recette avec un
nouvel ingrédient est marquée « à vérifier » : elle n'est jamais proposée à une famille qui a une allergie,
tant qu'une personne n'a pas vérifié l'ingrédient (champ `aVerifier` à mettre à `false` dans Firestore).
Les calories et les régimes sont calculés par le code.

## Ce qu'il faut une seule fois

1. **Compte de service Firebase** : Console Firebase → Paramètres du projet → Comptes de service →
   « Générer une nouvelle clé privée ». Gardez le fichier **hors du dépôt**.
2. **Un contact** pour les sites lus (en-tête User-Agent, demandé par Wikimedia) : l'adresse de l'équipe.
3. **Gemini gratuit pour l'application** : dans le dossier du projet, `npx -y firebase-tools@latest init ailogic`
   (active l'API Gemini Developer, offre gratuite, sans formule Blaze).

Dans PowerShell :

```powershell
$env:GOOGLE_APPLICATION_CREDENTIALS = "C:\cles\dbarti-compte-service.json"
$env:DBARTI_CONTACT = "adresse de contact de l'équipe"
$env:GROQ_API_KEY = "gsk_..."        # ou : $env:DBARTI_IA = "ollama"
cd serveur
npm ci
npx -y firebase-tools@latest deploy --only firestore:rules
npm run semer
npm run prix
npm run recettes:initiales -- --max=300
```

Pour la nuit : GitHub → Settings → Secrets and variables → Actions, créez `FIREBASE_COMPTE_SERVICE`
(le contenu du fichier JSON), `DBARTI_CONTACT`, et si vous voulez `GROQ_API_KEY`. Sans clé Groq, le
fichier `.github/workflows/collecte-quotidienne.yml` installe Ollama et un modèle libre.

## Tests

```powershell
npm run verifier    # types TypeScript + tests (aucun appel réseau, aucune clé)
```

## La preuve en direct

`npm run preuve` lit une recette sans compte (200), puis essaie de lire les comptes (403, refusé par `firestore.rules`).
Avec un compte de démonstration, il se connecte et affiche chaque changement du frigo en direct :

```powershell
$env:DBARTI_DEMO_EMAIL = "le compte de démonstration"
$env:DBARTI_DEMO_MDP = "son mot de passe"
npm run preuve
```

## Ce qui reste gratuit, et jusqu'où

- **Firestore (Spark)** : 50 000 lectures et 20 000 écritures par jour. L'application ne relit que les nouveautés,
  la collecte n'écrit que les prix qui changent.
- **Gemini (offre gratuite)** : un nombre de demandes par jour pour tout le projet. Au-delà, la semaine est faite
  par le code. Google peut utiliser les demandes de l'offre gratuite pour améliorer ses produits : c'est pourquoi
  l'application n'envoie ni nom, ni e-mail, ni allergie.
- **GitHub Actions** : gratuit pour un dépôt public.

## Données et droits

- **Carrefour** : l'équipe a vérifié que la collecte est permise. Le collecteur lit seulement les rayons d'aliments,
  une page à la fois avec une pause, et s'identifie. Les photos de produits ne sont pas copiées : la base garde
  leur adresse sur carrefour.tn.
- **Wikibooks** : licence CC BY-SA 4.0. La source est enregistrée et affichée sur chaque recette ; une recette
  adaptée garde la même licence.
- **Photos des plats et des ingrédients** : Wikimedia Commons, seulement sous licence libre, avec l'auteur,
  affichés dans l'application. Chaque ingrédient a un nom anglais (dernière colonne de `ingredients.txt`)
  pour la recherche. Un plat sans photo trouvée prend celle de son ingrédient principal (le plus lourd,
  les épices en dernier) : l'application dresse alors une assiette avec ses ingrédients. Avec une clé Groq, une IA
  regarde chaque photo trouvée automatiquement et refuse un mauvais plat ou une photo laide ; `photos.txt` garde
  les choix de l'équipe.
