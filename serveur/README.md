# Serveur Dbarti

Le serveur fait trois choses :

| Quoi | Où ça tourne | Quand |
|---|---|---|
| Composer la semaine avec Claude (`composerSemaine`) | Cloud Functions (Firebase, formule Blaze) | à chaque « Préparer ma semaine » |
| Lire les prix de carrefour.tn (`npm run prix`) | GitHub Actions | chaque nuit à 3 h |
| Ajouter 5 recettes du monde (`npm run recettes:du-jour`) | GitHub Actions | chaque nuit, après les prix |
| Remplir la base avec Wikibooks (`npm run recettes:initiales`) | à la main, ou GitHub Actions à la demande | une fois au début |

**Règle de sûreté :** l'IA lit, traduit et choisit ; le code décide. Les allergènes d'un nouvel
ingrédient sont ceux proposés par l'IA **plus** ceux trouvés par des mots du nom (« beurre » → lactose).
Une recette avec un nouvel ingrédient est marquée « à vérifier » : elle n'est jamais proposée à une
famille qui a une allergie, tant qu'une personne n'a pas vérifié l'ingrédient (champ `aVerifier`).

## Ce qu'il faut une seule fois

1. **Compte de service Firebase** (pour que les tâches écrivent dans Firestore) :
   Console Firebase → Paramètres du projet → Comptes de service → « Générer une nouvelle clé privée ».
   Gardez le fichier **hors du dépôt** (par exemple `C:\cles\dbarti-compte-service.json`).
2. **Clé de l'API Claude** : [console.anthropic.com](https://console.anthropic.com) → API Keys.
3. **Un contact** pour les sites lus (en-tête User-Agent, demandé par Wikimedia) : l'adresse e-mail
   de l'équipe ou la page GitHub du projet.

Dans PowerShell, pour la session :

```powershell
$env:GOOGLE_APPLICATION_CREDENTIALS = "C:\cles\dbarti-compte-service.json"
$env:ANTHROPIC_API_KEY = "sk-ant-..."
$env:DBARTI_CONTACT = "adresse de contact de l'équipe"
cd serveur
npm ci
```

## Mettre en ligne, dans l'ordre

```powershell
npx -y firebase-tools@latest deploy --only firestore:rules   # règles de sécurité
npm run semer                                                 # les 22 recettes de départ
npm run prix                                                  # les prix de Carrefour (environ 10 minutes)
npm run recettes:initiales -- --max=300                       # 300 recettes de Wikibooks ; relancer pour la suite
```

Puis la fonction de l'agent IA (formule **Blaze** obligatoire pour Cloud Functions) :

```powershell
npx -y firebase-tools@latest functions:secrets:set ANTHROPIC_API_KEY
npx -y firebase-tools@latest deploy --only functions
```

Sans cette fonction, l'application compose la semaine **sans IA** (elle le dit), et tout le reste marche.

Pour la nuit, dans GitHub → Settings → Secrets and variables → Actions, créez `FIREBASE_COMPTE_SERVICE`
(le contenu du fichier JSON), `ANTHROPIC_API_KEY` et `DBARTI_CONTACT`. Le fichier
`.github/workflows/collecte-quotidienne.yml` fait le reste.

## Tests

```powershell
npm run verifier    # types TypeScript + tests (aucun appel réseau, aucune clé)
```

## Coûts estimés (à vérifier sur la console Anthropic)

| Tâche | Modèle | Estimation |
|---|---|---|
| Une semaine | Claude Haiku 5.5 | moins d'un centime de dollar |
| 300 recettes Wikibooks | Claude Haiku 5.5 | environ 1 $ |
| 5 recettes du jour | Claude Sonnet 5.5 + recherche web | environ 0,10 à 0,30 $ par nuit (pages lues et recherches payantes) |

Les modèles se changent sans toucher au code : `DBARTI_MODELE_COURT`, `DBARTI_MODELE_RECHERCHE`.
Firestore reste dans l'offre gratuite tant que l'application ne relit que les nouveautés (c'est le cas)
et que la collecte n'écrit que les prix qui changent (c'est le cas).

## Données et droits

- **Carrefour** : l'équipe a vérifié que la collecte est permise. Le collecteur lit seulement les rayons
  d'aliments, une page à la fois avec une pause, et s'identifie (User-Agent). Les photos de produits ne
  sont pas copiées : la base garde seulement leur adresse sur carrefour.tn.
- **Wikibooks** : licence CC BY-SA 4.0. La source est enregistrée et affichée sur chaque recette ;
  une recette adaptée garde la même licence.
- **Recettes du web** : les ingrédients et les quantités sont des faits ; les étapes sont réécrites par
  l'IA, la page d'origine est citée, aucune photo n'est copiée (les photos viennent de Wikimedia Commons,
  avec auteur et licence).
