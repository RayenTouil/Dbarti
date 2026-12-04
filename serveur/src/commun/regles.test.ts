import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { allergenesDuNom, identifiant, kcalParPortion, raisonDuRefus, regimesCompatibles } from './regles.js';
import type { Ingredient, Profil, Recette } from './types.js';

const ingredients = new Map<string, Ingredient>([
  ['pois-chiche', { id: 'pois-chiche', nom: 'Pois chiches', rayon: 'Épicerie', kcalPour100g: 140, categorie: 'vegetal' }],
  ['oeuf', { id: 'oeuf', nom: 'Œufs', rayon: 'Crèmerie', kcalPour100g: 145, allergenes: ['oeufs'], categorie: 'oeuf', grammesParPiece: 55 }],
  ['thon', { id: 'thon', nom: 'Thon', rayon: 'Épicerie', kcalPour100g: 116, allergenes: ['poisson'], categorie: 'poisson' }],
  ['penne', { id: 'penne', nom: 'Penne', rayon: 'Épicerie', kcalPour100g: 350, allergenes: ['gluten'], categorie: 'vegetal' }],
  ['harissa', { id: 'harissa', nom: 'Harissa', rayon: 'Épicerie', kcalPour100g: 70, categorie: 'vegetal', aVerifier: true }],
]);

const yasmine: Profil = {
  objectif: 'equilibre', regime: 'aucun', allergies: ['arachides'], exclus: [], cuisinesPreferees: [],
  tempsMaxMinutes: 30, nbPersonnes: 1, budgetHebdoDT: 60, equipements: ['plaque', 'poele'], besoinKcal: 2090,
};

function recette(lignes: Recette['lignes'], autre: Partial<Recette> = {}): Recette {
  return {
    id: 'x', titre: 'X', photoUrl: '', tempsPreparationMin: 20, portions: 2, kcalParPortion: 0,
    regimesCompatibles: regimesCompatibles(lignes, ingredients), cuisine: 'Orientale', typesRepas: ['dejeuner'],
    lignes, etapes: [{ ordre: 1, instruction: 'Cuire.' }], equipements: ['plaque'], statut: 'verifiee', ...autre,
  };
}

describe('raisonDuRefus', () => {
  it('allergie, aliment exclu, régime, appareil sans méthode ; null si sûre', () => {
    const ojja = recette([{ ingredient: 'oeuf', quantite: 4, unite: 'pièce' }]);
    assert.equal(raisonDuRefus(ojja, yasmine, ingredients), null);
    assert.equal(raisonDuRefus(ojja, { ...yasmine, allergies: ['oeufs'] }, ingredients), 'Allergie : oeufs');
    assert.equal(raisonDuRefus(ojja, { ...yasmine, exclus: ['oeuf'] }, ingredients), 'Aliment exclu : œufs');
    assert.equal(raisonDuRefus(ojja, { ...yasmine, regime: 'vegane' }, ingredients), 'Régime vegane');
    const four = recette([{ ingredient: 'pois-chiche', quantite: 200, unite: 'g' }], { equipements: ['four'] });
    assert.equal(raisonDuRefus(four, yasmine, ingredients), 'Il faut : four');
    const avecMethode = { ...four, methodes: { four: { description: 'Sans four : à la poêle.' } } };
    assert.equal(raisonDuRefus(avecMethode, yasmine, ingredients), null);
  });

  it('ingrédient pas encore vérifié : refusé seulement pour une famille allergique', () => {
    const r = recette([{ ingredient: 'harissa', quantite: 20, unite: 'g' }]);
    assert.equal(raisonDuRefus(r, yasmine, ingredients), 'Allergènes pas encore vérifiés');
    assert.equal(raisonDuRefus(r, { ...yasmine, allergies: [] }, ingredients), null);
  });
});

describe('calculs depuis les ingrédients', () => {
  it('régimes : le thon exclut végétarien et végane ; les penne excluent sans gluten', () => {
    assert.deepEqual(regimesCompatibles([{ ingredient: 'pois-chiche', quantite: 1, unite: 'g' }], ingredients), ['vegetarien', 'vegane', 'sansGluten']);
    assert.deepEqual(regimesCompatibles([{ ingredient: 'oeuf', quantite: 1, unite: 'pièce' }], ingredients), ['vegetarien', 'sansGluten']);
    assert.deepEqual(regimesCompatibles([{ ingredient: 'thon', quantite: 1, unite: 'g' }, { ingredient: 'penne', quantite: 1, unite: 'g' }], ingredients), []);
  });

  it('calories par portion, arrondies à 10 ; null si une pièce n’a pas de poids', () => {
    const lignes = [{ ingredient: 'oeuf', quantite: 4, unite: 'pièce' as const }, { ingredient: 'penne', quantite: 200, unite: 'g' as const }];
    assert.equal(kcalParPortion(lignes, 2, ingredients), 510); // (4×55×1,45 + 200×3,5) / 2 = 509,5
    assert.equal(kcalParPortion([{ ingredient: 'thon', quantite: 2, unite: 'pièce' }], 1, ingredients), null);
  });

  it('allergènes repérés dans un nom, même si l’IA les oublie', () => {
    assert.deepEqual(allergenesDuNom('Beurre de cacahuète'), ['arachides', 'lactose']);
    assert.deepEqual(allergenesDuNom('Semoule fine'), ['gluten']);
    assert.deepEqual(allergenesDuNom('Crème de sésame (tahini)'), ['lactose', 'sesame']);
    assert.deepEqual(allergenesDuNom('Carottes'), []);
  });

  it('identifiants lisibles et stables', () => {
    assert.equal(identifiant('Œufs brouillés à la harissa !'), 'oeufs-brouilles-a-la-harissa');
  });
});
