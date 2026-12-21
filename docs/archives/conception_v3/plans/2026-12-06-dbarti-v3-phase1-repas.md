# Dbarti v3, phase 1 — Plat principal, accompagnement, vignettes avec nom

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (exécution « native » demandée par l'utilisateur : « START »). Steps use checkbox (`- [ ]`) syntax.

**Goal:** un déjeuner ou un dîner a toujours un vrai plat, complété par un accompagnement seulement quand il le faut ; toutes les listes montrent des vignettes identiques avec le nom des plats ; plus aucun message d'incertitude.

**Architecture:** le rôle d'une recette (`RoleRecette`) est calculé par le serveur (règles + liste d'exceptions de l'équipe) et lu par l'app (défaut déduit si absent). Les agents ne proposent que des plats principaux au déjeuner et au dîner ; `ServicePlanning` ajoute ensuite l'accompagnement (sûr pour le profil) quand le plat couvre moins de 80 % de la cible du repas. `Repas` porte un `accompagnement` optionnel compté partout (kcal, coût, courses, vérification).

**Tech Stack:** Flutter 3.47 / Dart 3.13 (provider, Hive), serveur TypeScript (node:test).

**Spec:** `docs/superpowers/specs/2026-12-06-dbarti-v3-design.md`

## Global Constraints
- Aucun signe d'incertitude dans l'app : supprimer « Prix de démonstration », « Prix indicatifs… », « Composée sans IA… », « Données de démonstration… ». Les messages de sécurité allergies restent.
- Tutoiement/vouvoiement : garder le vouvoiement existant des écrans (la phase intro utilisera le tutoiement demandé).
- Glaçure : Bagel Fat One + Rubik, couleurs `Couleurs`, aucune nouvelle police ni couleur.
- Cibles par repas : petit-déjeuner 25 %, déjeuner 40 %, dîner 35 % du besoin du jour.
- Seuil d'accompagnement : plat < 80 % de la cible du repas.

## Review Focus
- Profil allergique : l'accompagnement ajouté doit passer `raisonDuRefus` comme le plat (test dans Task 3).
- Changement de profil (`reverifier`) : un accompagnement devenu interdit est retiré ou remplacé (test Task 3).
- Remplacer un repas : l'accompagnement est recalculé pour le nouveau plat (test Task 3).
- Ancien planning enregistré sans `accompagnement` : se relit sans erreur (test Task 2).
- Texte agrandi à 200 % : nom sous la vignette sur deux lignes sans débordement (test Task 4, tailles_test).

---

### Task 1: Rôle des recettes (serveur)
**Files:** Modify `serveur/src/commun/types.ts`, `serveur/src/commun/regles.ts`, `serveur/src/recettes/monde.ts`, `serveur/src/taches/semer.ts`; Create `serveur/donnees/monde/roles.txt`; Test `serveur/src/commun/regles.test.ts`.
**Produces:** `type RoleRecette = 'plat'|'accompagnement'|'entree'|'soupe'|'dessert'|'petitDejeuner'`; `roleDe(titre: string, typesRepas: TypeRepas[], kcal: number, exceptions?: Map<string, RoleRecette>): RoleRecette`; champ `role` sur `Recette`.
- [ ] Test : « Salade méchouia » → entree ; « Houmous » → entree ; « Riz au vermicelle libanais » → accompagnement ; « Chorba frik » (320 kcal) → soupe ; « Lablabi » (exception) → plat ; « Couscous au poulet » → plat ; « Porridge » (pd seul) → petitDejeuner ; « Makroud » → dessert.
- [ ] Implémenter `roleDe` (mots du titre normalisés, exceptions d'abord), écrire `role` dans `lireRecettes` et pour les 22 recettes de départ dans `semer.ts`.
- [ ] Revue humaine : imprimer toutes les recettes non « plat » et corriger `roles.txt`.
- [ ] `npm run verifier`, commit.

### Task 2: Rôle et accompagnement dans les modèles (app)
**Files:** Modify `mobile/lib/modeles/enumerations.dart`, `recette.dart`, `repas.dart`, `planning_semaine.dart`, `liste_courses.dart`, `services/service_planning.dart` (coutRepas), `assets/donnees/recettes.json` (rôle des 22) ; Test `mobile/test/repas_accompagnement_test.dart`.
**Produces:** `enum RoleRecette`; `Recette.role`, `Recette.estPlatPrincipal` (plat, ou soupe ≥ 450 kcal) ; `Repas.accompagnement` (`Recette?`), `Repas.kcal` = plat + accompagnement, `Repas.recettes` (plat puis accompagnement), `Repas.changerAccompagnement(Recette?)`, JSON `accompagnement`.
- [ ] Tests : kcal additionnées ; JSON aller-retour ; ancien JSON sans champ ; la liste de courses additionne les lignes des deux recettes.
- [ ] Implémenter, `flutter analyze`, tests, commit.

### Task 3: Composer : plat principal d'abord, accompagnement si utile
**Files:** Modify `externes/agent_ia_local.dart`, `externes/agent_ia_gemini.dart`, `services/service_planning.dart`; Create `services/accompagnement.dart`; Test `mobile/test/accompagnement_test.dart`.
**Produces:** `Recette? choisirAccompagnement(Recette plat, TypeRepas type, int besoinKcalJour, Iterable<Recette> candidates, {Set<Recette> dejaPris})`.
- [ ] Tests : plat copieux (≥ 80 %) → null ; poisson grillé léger → accompagnement le plus proche de la cible, féculent préféré si le plat n'en a pas ; aucun accompagnement allergène pour un profil allergique ; jamais un accompagnement/entrée comme plat au déjeuner/dîner dans une semaine générée (local et Gemini) ; `reverifier` retire un accompagnement devenu interdit ; `remplacer` recalcule l'accompagnement.
- [ ] Implémenter, tests, commit.

### Task 4: Vignette uniforme avec nom
**Files:** Modify `composants/assiette.dart` (nouveau `VignettePlat`, `Carreau` retiré), `ecrans/ecran_12_generation.dart`, `ecran_12_semaine.dart`, `ecran_19_recettes.dart`, `ecran_13_remplacer_repas.dart`, `ecran_12_aujourdhui.dart` (ligne « + accompagnement ») ; Test `mobile/test/vignette_test.dart`, `tailles_test.dart`.
**Produces:** `VignettePlat({required Repas? repas, Recette? recette, double taille})` : photo ronde dans une assiette crème unique (sans teinte par repas), nom du plat dessous (2 lignes max), « + Salade méchouia » en petit si accompagnement.
- [ ] Tests : le nom de chacun des 21 plats est visible sur l'écran de génération ; « + accompagnement » affiché ; pas de débordement à 200 %.
- [ ] Implémenter (impeccable craft-floor, mobile-app-ui-design), captures, commit.

### Task 5: Supprimer les messages d'incertitude
**Files:** Modify `ecran_16_liste_courses.dart`, `ecran_12_generation.dart` (sans-ia), `a_propos.dart`, tests associés.
- [ ] Tests : aucun texte contenant « démonstration », « indicatif », « sans IA », « estimé » dans les écrans du parcours.
- [ ] Implémenter, tests complets, captures, commit, push.

## Phases suivantes (plans séparés)
2. Logo (3 propositions), intro 6 slides, README.  3. Revue des photos.  4. Prix de référence + Carrefour amélioré.  5. Étapes détaillées (lots).
