import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { describe, it } from 'node:test';

import { identifiant } from '../commun/regles.js';
import { lireIngredients, lireRecettes } from './monde.js';

const dossier = new URL('../../donnees/monde/', import.meta.url);
const lire = (nom: string) => readFileSync(new URL(nom, dossier), 'utf8');

describe('format des recettes du monde', () => {
  const ingredients = new Map(lireIngredients(`
✓ oeuf | Œufs | Crèmerie | 145 | oeufs | oe | 55
tomate | Tomates | Fruits et légumes | 18 |  | vg
semoule | Semoule moyenne | Épicerie | 360 |  | vg
`).map((i) => [i.id, i]));

  it('ingrédients : allergènes complétés par le nom, « ✓ » = vérifié', () => {
    assert.deepEqual(ingredients.get('semoule')!.allergenes, ['gluten']);
    assert.equal(ingredients.get('oeuf')!.aVerifier, false);
    assert.equal(ingredients.get('tomate')!.aVerifier, true);
  });

  it('recette : calories, régimes et statut calculés', () => {
    const { recettes, erreurs } = lireRecettes(`
Chakchouka | OR | pd,di | 25 | 2 | pl,po | Tunisie | shakshuka
oeuf 4 p, tomate 400 g
Faites cuire les tomates. {10} | Cassez les œufs dessus. {5}
`, ingredients);
    assert.deepEqual(erreurs, []);
    const r = recettes[0]!;
    assert.equal(r.id, 'm-chakchouka');
    assert.equal(r.kcalParPortion, 200);
    assert.deepEqual(r.regimesCompatibles, ['vegetarien', 'sansGluten']);
    assert.equal(r.statut, 'a_verifier');
    assert.deepEqual(r.etapes[0], { ordre: 1, instruction: 'Faites cuire les tomates.', dureeMinuteur: 10 });
  });

  it('erreurs claires : ingrédient inconnu, cuisine inconnue', () => {
    const { erreurs } = lireRecettes('A | XX | dj | 10 | 1 | pl | ? | a\noeuf 1 p\nCuire.\n\nB | OR | dj | 10 | 1 | pl | ? | b\nfromage 1 p\nCuire.', ingredients);
    assert.equal(erreurs.length, 2);
    assert.match(erreurs[1]!, /inconnu « fromage »/);
  });
});

describe('les fichiers de l’équipe', () => {
  const ingredients = lireIngredients(lire('ingredients.txt'));
  const parId = new Map(ingredients.map((i) => [i.id, i]));
  const fichiers = readdirSync(dossier).filter((f) => f.startsWith('recettes-'));
  const toutes = fichiers.flatMap((f) => {
    const { recettes, erreurs } = lireRecettes(lire(f), parId);
    assert.deepEqual(erreurs, [], `${f} : ${erreurs.join('\n')}`);
    return recettes;
  });

  it('au moins 500 recettes, sans doublon', () => {
    assert.ok(toutes.length >= 500, `${toutes.length} recettes`);
    const ids = toutes.map((r) => r.id);
    assert.equal(new Set(ids).size, ids.length, `doublons : ${ids.filter((x, i) => ids.indexOf(x) !== i).join(', ')}`);
  });

  it('identifiants d’ingrédients uniques ; toutes les cuisines et tous les repas sont couverts', () => {
    assert.equal(new Set(ingredients.map((i) => i.id)).size, ingredients.length);
    for (const c of ['Tunisienne', 'Italienne', 'Française', 'Méditerranéenne', 'Orientale', 'Indienne', 'Asiatique', 'Mexicaine', 'Américaine']) {
      assert.ok(toutes.filter((r) => r.cuisine === c).length >= 20, `${c} : trop peu de recettes`);
    }
    assert.ok(toutes.filter((r) => r.typesRepas.includes('petitDejeuner')).length >= 60);
    assert.ok(toutes.filter((r) => r.regimesCompatibles.includes('vegane')).length >= 60);
    assert.ok(toutes.filter((r) => r.regimesCompatibles.includes('sansGluten')).length >= 150);
  });

  it('pas de recette en double avec les 22 recettes de départ', () => {
    const depart = JSON.parse(readFileSync(new URL('../../../mobile/assets/donnees/recettes.json', import.meta.url), 'utf8')) as Array<{ titre: string }>;
    const titres = new Set(depart.map((r) => identifiant(r.titre)));
    assert.deepEqual(toutes.filter((r) => titres.has(identifiant(r.titre))).map((r) => r.titre), []);
  });
});

describe('étapes détaillées', () => {
  // Les fichiers déjà réécrits en étapes détaillées ; les autres suivent, par lots.
  const DETAILLES = ['recettes-01-tunisie.txt', 'recettes-02-maghreb.txt', 'recettes-21-tunisie-suite.txt', 'recettes-22-maghreb-orient.txt', 'recettes-23-afrique-mediterranee.txt', 'recettes-24-europe.txt', 'recettes-25-inde-suite.txt', 'recettes-26-asie-suite.txt', 'recettes-27-ameriques-suite.txt', 'recettes-28-matin-et-americaines.txt', 'recettes-03-moyen-orient.txt', 'recettes-04-afrique.txt', 'recettes-05-mediterranee.txt', 'recettes-06-italie.txt', 'recettes-07-italie-suite.txt', 'recettes-08-france.txt', 'recettes-09-france-europe.txt', 'recettes-10-inde.txt', 'recettes-11-asie-sud.txt', 'recettes-12-chine.txt', 'recettes-13-japon-coree.txt', 'recettes-14-asie-sud-est.txt', 'recettes-15-mexique.txt', 'recettes-16-amerique-latine.txt', 'recettes-17-amerique-nord.txt', 'recettes-18-anglophones.txt', 'recettes-19-mediterranee-suite.txt', 'recettes-20-petits-dejeuners-vegetal.txt', 'recettes-29-tunisie-quotidien.txt'];

  it('une étape courte, une cuisson sans feu ni minuteur et un ingrédient oublié sont signalés', async () => {
    const { defautsDesEtapes } = await import('../commun/etapes.js');
    const defauts = defautsDesEtapes({
      lignes: [{ ingredient: 'huile-olive', quantite: 10, unite: 'ml' }, { ingredient: 'oeuf', quantite: 2, unite: 'pièce' }],
      etapes: [
        { ordre: 1, instruction: 'Préparation : cassez les œufs dans un bol et battez-les à la fourchette avec une pincée de sel.' },
        { ordre: 2, instruction: 'Faites cuire.' },
      ],
    });
    assert.deepEqual(defauts, ['2 étapes (au moins 4)', 'huile-olive absent des étapes', 'étape 2 trop courte', 'étape 2 : quel feu ?', 'étape 2 : sans minuteur']);
  });

  for (const fichier of DETAILLES) {
    it(`${fichier} : chaque recette est détaillée`, async () => {
      const { defautsDesEtapes } = await import('../commun/etapes.js');
      const dossier = new URL('../../donnees/monde/', import.meta.url);
      const ingredients = lireIngredients(readFileSync(new URL('ingredients.txt', dossier), 'utf8'));
      const { recettes } = lireRecettes(readFileSync(new URL(fichier, dossier), 'utf8'), new Map(ingredients.map((i) => [i.id, i])));
      const defauts = recettes.flatMap((r) => defautsDesEtapes(r).map((d) => `${r.titre} : ${d}`));
      assert.deepEqual(defauts, []);
    });
  }
});
