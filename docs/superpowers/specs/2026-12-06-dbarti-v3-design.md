# Dbarti v3 — design validé le 6 décembre 2026

Demandes de l'utilisateur (6 décembre) : intro animée au premier lancement, logo et README à jour,
bonnes photos, prix pour chaque ingrédient, étapes de cuisson très détaillées, un vrai plat au
déjeuner et au dîner, vignettes uniformes avec le nom de chaque plat.

Règle de ton (utilisateur) : **aucun signe d'incertitude** dans l'app (« prix estimé », « prix
indicatifs », « pas de mise à jour depuis… », « données de démonstration » sont supprimés). Les
avertissements de sécurité allergies restent : ils protègent, ils ne doutent pas.

## 1. Repas : plat principal et accompagnement
- Chaque recette a un `role` : `plat`, `accompagnement`, `entree` (salades, méchouia, dips),
  `soupe`, `dessert`, `petitDejeuner`. Rôle écrit dans les fichiers de l'équipe (colonne de l'en-tête),
  déduit par des règles pour les recettes collectées.
- Déjeuner et dîner : toujours un `plat` (ou une `soupe` complète marquée plat). Jamais un
  accompagnement ou une entrée seuls.
- Pas de règle fixe d'accompagnement : si le plat couvre au moins 80 % de l'énergie visée pour ce
  repas, rien n'est ajouté ; sinon le planning ajoute l'accompagnement ou l'entrée compatible
  (allergies, régime, exclusions, équipement, temps) qui rapproche le plus de la cible, en préférant
  un féculent si le plat n'en a pas et des légumes sinon.
- Affichage « Poisson grillé + Salade méchouia ». Calories, coût, allergies et liste de courses
  comptent les deux. Remplacer un repas remplace le plat ; l'accompagnement est recalculé.

## 2. Vignettes uniformes
- Une seule forme pour toutes les listes (semaine, génération, recettes, remplacement) : photo ronde
  dans une assiette crème identique, sans couleur par repas ; nom du plat (et de l'accompagnement)
  sous chaque photo, y compris sur l'écran de génération.

## 3. Logo, intro, README
- Logo Glaçure : 3 propositions, l'utilisateur choisit ; icône Android adaptative + README.
- Intro au premier lancement : 6 slides animées, ton chaleureux et simple, tutoiement, « Passer »
  toujours visible, montrée une seule fois (Hive). 1 logo et émail qui coule ; 2 « Dis-nous qui mange
  à ta table » ; 3 « On compose ta semaine » (21 assiettes qui se posent) ; 4 « Sans risque pour tes
  allergies » ; 5 « Cuisine pas à pas » ; 6 « Ta liste de courses en dinars » + Commencer.
- Respect de « réduire les animations » du téléphone.
- README : captures réelles des écrans Glaçure, logo, installation de l'APK.

## 4. Photos
- Revue visuelle de toutes les photos des recettes (planches de 48). Les fausses sont remplacées
  par une meilleure photo libre, sinon par l'assiette Glaçure illustrée (jamais une photo trompeuse).
- La liste des photos refusées est gardée dans les fichiers de l'équipe ; la tâche de nuit ne les
  reprend jamais.

## 5. Prix pour chaque ingrédient
- `serveur/donnees/prix-reference.txt` : un prix (au kg, au L ou à la pièce) pour chacun des
  ingrédients, avec source et date (open data agridata.tn, rapports ONAGRI, prix plafonnés de l'État,
  relevés de l'équipe). Publié dans Firestore avec les ingrédients.
- L'app prend le produit Carrefour relié quand il existe, sinon le prix de référence, présenté
  comme un article normal (sans mention « estimé »).
- Carrefour : poids lu aussi dans la description du produit ; Groq relie les produits restants,
  le code vérifie chaque proposition (unité convertible, rayon alimentaire, produit non transformé).

## 6. Étapes de cuisson très détaillées
- Réécrites à la main pour toutes les recettes, par lots (Tunisie et Maghreb d'abord).
- Chaque recette commence par une étape « Préparation » ingrédient par ingrédient (laver, éplucher,
  couper : forme et taille). Chaque étape dit : l'action précise, le feu (doux, moyen, vif), la
  durée (minuteur), le signe que c'est prêt, et une astuce quand elle aide.
- Tests : longueur minimale par étape, chaque ingrédient cité au moins une fois dans les étapes,
  minuteurs cohérents avec la durée totale.

## Ordre
1. Rôles + plat/accompagnement + vignettes avec noms ; suppression des messages d'incertitude.
2. Logo, intro, README.  3. Photos.  4. Prix.  5. Étapes (plusieurs lots).
