import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { describe, it } from 'node:test';

import type { Ingredient } from '../commun/types.js';
import { lireIngredients, lireRecettes } from './monde.js';
import { photoDeSecours, recherches } from './photos.js';

const photo = { auteur: 'A', licence: 'CC BY 4.0', page: 'https://commons.wikimedia.org/x' };

describe('photos', () => {
  it('recherches : du plus précis au plus large', () => {
    assert.deepEqual(recherches('chicken tinga'), ['chicken tinga', 'tinga']);
    assert.deepEqual(recherches('lime chicken soup'), ['lime chicken soup', 'lime chicken', 'soup']);
    assert.deepEqual(recherches('shakshuka'), ['shakshuka']);
  });

  it('secours : l’ingrédient le plus lourd avec une photo, une épice en dernier recours', () => {
    const ing = new Map<string, Ingredient & { photoUrl?: string; photo?: typeof photo }>([
      ['oeuf', { id: 'oeuf', nom: 'Œufs', rayon: '', kcalPour100g: 145, grammesParPiece: 55, photoUrl: 'u-oeuf', photo }],
      ['tomate', { id: 'tomate', nom: 'Tomates', rayon: '', kcalPour100g: 18, photoUrl: 'u-tomate', photo }],
      ['cumin', { id: 'cumin', nom: 'Cumin', rayon: '', kcalPour100g: 375, photoUrl: 'u-cumin', photo }],
      ['riz', { id: 'riz', nom: 'Riz', rayon: '', kcalPour100g: 350 }],
    ]);
    const lignes = [
      { ingredient: 'cumin', quantite: 900, unite: 'g' as const },
      { ingredient: 'riz', quantite: 800, unite: 'g' as const },
      { ingredient: 'oeuf', quantite: 4, unite: 'pièce' as const },
      { ingredient: 'tomate', quantite: 400, unite: 'g' as const },
    ];
    // Riz (800 g) n'a pas de photo ; tomate 400 g > œufs 4 × 55 g ; le cumin est ignoré.
    assert.equal(photoDeSecours(lignes, ing)?.ingredient, 'tomate');
    assert.equal(photoDeSecours([lignes[0]!, lignes[1]!], ing)?.ingredient, 'cumin');
    assert.equal(photoDeSecours([lignes[1]!], ing), null);
  });

  it('chaque ingrédient et chaque recette du monde a un nom pour sa photo', () => {
    const dossier = new URL('../../donnees/monde/', import.meta.url);
    const ingredients = lireIngredients(readFileSync(new URL('ingredients.txt', dossier), 'utf8'));
    assert.deepEqual(ingredients.filter((i) => !i.nomPhoto).map((i) => i.id), []);
    const parId = new Map(ingredients.map((i) => [i.id, i]));
    for (const f of readdirSync(dossier).filter((f) => f.startsWith('recettes-'))) {
      const { recettes } = lireRecettes(readFileSync(new URL(f, dossier), 'utf8'), parId);
      assert.deepEqual(recettes.filter((r) => !r.nomPhoto).map((r) => r.titre), [], f);
      // Chaque plat a au moins un ingrédient montrable en photo de secours.
      const montrables = recettes.filter((r) => photoDeSecours(r.lignes, new Map(ingredients.map((i) => [i.id, { ...i, photoUrl: 'u', photo }])))).length;
      assert.equal(montrables, recettes.length, f);
    }
  });
});
