import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import type { Ingredient, Profil, Recette, TypeRepas } from '../commun/types.js';
import { composerSemaine, consigneSemaine, ErreurSemaine, type ChoixIA } from './composer.js';

const ingredients = new Map<string, Ingredient>([
  ['pois-chiche', { id: 'pois-chiche', nom: 'Pois chiches', rayon: 'Épicerie', kcalPour100g: 140, categorie: 'vegetal' }],
  ['cacahuete', { id: 'cacahuete', nom: 'Cacahuètes', rayon: 'Épicerie', kcalPour100g: 600, allergenes: ['arachides'], categorie: 'vegetal' }],
]);

let n = 0;
function recette(types: TypeRepas[], ingredient = 'pois-chiche'): Recette {
  n++;
  return {
    id: `r${String(n).padStart(2, '0')}`, titre: `Plat ${n}`, photoUrl: '', tempsPreparationMin: 20, portions: 2, kcalParPortion: 600,
    regimesCompatibles: ['vegetarien', 'vegane', 'sansGluten'], cuisine: 'Orientale', typesRepas: types,
    lignes: [{ ingredient, quantite: 100, unite: 'g' }], etapes: [{ ordre: 1, instruction: 'Cuire.' }], equipements: ['plaque'], statut: 'verifiee',
  };
}

const recettes = [
  ...Array.from({ length: 4 }, () => recette(['petitDejeuner'])),
  ...Array.from({ length: 6 }, () => recette(['dejeuner', 'diner'])),
  recette(['dejeuner', 'diner'], 'cacahuete'),
];
const interdite = recettes.at(-1)!.id;

const profil: Profil = {
  objectif: 'equilibre', regime: 'aucun', allergies: ['arachides'], exclus: [], cuisinesPreferees: ['Orientale'],
  tempsMaxMinutes: 30, nbPersonnes: 4, budgetHebdoDT: 200, equipements: ['plaque'], besoinKcal: 2030,
};

const semaineIA = (dejeuner: string): ChoixIA => ({
  jours: Array.from({ length: 7 }, () => ({ petitDejeuner: 'r01', dejeuner, diner: 'r06' })),
});

describe('composer la semaine', () => {
  it('l’IA ne voit ni nom, ni allergie, ni recette interdite', () => {
    const c = consigneSemaine(profil, recettes.slice(0, -1), 0);
    assert.doesNotMatch(c, /arachide|Leïla|@/);
    assert.doesNotMatch(c, new RegExp(interdite));
  });

  it('les choix de l’IA sont gardés quand ils sont sûrs', async () => {
    const s = await composerSemaine(profil, recettes, ingredients, async () => semaineIA('r05'));
    assert.equal(s.repas.length, 21);
    assert.equal(s.ia, true);
    assert.deepEqual(s.repas.slice(0, 3).map((r) => r.recette), ['r01', 'r05', 'r06']);
  });

  it('une recette interdite ou inventée par l’IA est remplacée par le code', async () => {
    const s = await composerSemaine(profil, recettes, ingredients, async () => semaineIA(interdite));
    assert.ok(s.repas.every((r) => r.recette !== interdite));
    assert.equal(s.ia, false); // moins de 15 choix de l'IA retenus
    const inventee = await composerSemaine(profil, recettes, ingredients, async () => semaineIA('plat-imaginaire'));
    assert.ok(inventee.repas.every((r) => recettes.some((x) => x.id === r.recette)));
  });

  it('IA en panne : semaine complète composée par le code, différente selon la version', async () => {
    const a = await composerSemaine(profil, recettes, ingredients, async () => { throw new Error('panne'); }, 0);
    const b = await composerSemaine(profil, recettes, ingredients, async () => null, 1);
    assert.equal(a.repas.length, 21);
    assert.equal(a.ia, false);
    assert.notDeepEqual(a.repas.map((r) => r.recette), b.repas.map((r) => r.recette));
    for (let j = 0; j < 7; j++) {
      const jour = a.repas.filter((r) => r.jour === j).map((r) => r.recette);
      assert.equal(new Set(jour).size, 3);
    }
  });

  it('aucune recette possible pour un repas : message qui dit quoi changer', async () => {
    await assert.rejects(
      composerSemaine({ ...profil, equipements: [] }, recettes, ingredients, async () => null),
      (e: unknown) => e instanceof ErreurSemaine && /petit-déjeuner/.test(e.message),
    );
  });
});
