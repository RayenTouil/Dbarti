import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { describe, it } from 'node:test';

import { lireIngredients } from '../recettes/monde.js';
import { lirePrix } from './prix.js';
import type { Ingredient } from './types.js';

const ing = (id: string, grammesParPiece?: number): Ingredient => ({ id, nom: id, rayon: '', kcalPour100g: 1, ...(grammesParPiece ? { grammesParPiece } : {}) });
const parId = new Map([ing('tomate', 120), ing('lait'), ing('oeuf', 55), ing('sel')].map((i) => [i.id, i]));

describe('prix de référence', () => {
  it('un prix au kilo donne le prix du gramme, du pot et de la pièce', () => {
    const p = lirePrix('# en-tête\ntomate | 2.5 | kg | Sfax\n', parId).get('tomate')!;
    assert.equal(p.source, 'Sfax');
    assert.equal(p.parUnite.g, 0.0025);
    assert.equal(p.parUnite.ml, 0.0025);
    assert.equal(p.parUnite.pot, 0.3125);
    assert.equal(p.parUnite['pièce'], 0.3);
  });

  it('un prix à la pièce donne aussi le prix du gramme ; sans poids de pièce, pas de pièce', () => {
    const p = lirePrix('oeuf | 0.33 | pièce | E\nsel | 0.7 | kg | E\nlait | 1.35 | l | L', parId);
    assert.equal(p.get('oeuf')!.parUnite['pièce'], 0.33);
    assert.equal(p.get('oeuf')!.parUnite.g, 0.006);
    assert.equal(p.get('sel')!.parUnite['pièce'], undefined);
    assert.equal(p.get('lait')!.parUnite.ml, 0.00135);
  });

  it('refuse un ingrédient inconnu, un prix illisible, une unité inconnue, un doublon', () => {
    assert.throws(() => lirePrix('chou | 2 | kg | E', parId), /inconnu/);
    assert.throws(() => lirePrix('sel | deux | kg | E', parId), /illisible/);
    assert.throws(() => lirePrix('sel | 2 | botte | E', parId), /illisible/);
    assert.throws(() => lirePrix('sel | 2 | kg | E\nsel | 3 | kg | E', parId), /deux fois/);
  });

  it('chaque ingrédient du monde a un prix de référence, avec une source déclarée', () => {
    const monde = new URL('../../donnees/monde/', import.meta.url);
    const ingredients = lireIngredients(readFileSync(new URL('ingredients.txt', monde), 'utf8'));
    const texte = readFileSync(new URL('prix.txt', monde), 'utf8');
    const prix = lirePrix(texte, new Map(ingredients.map((i) => [i.id, i])));
    assert.deepEqual(ingredients.filter((i) => !prix.has(i.id)).map((i) => i.id), []);
    const declarees = new Set([...texte.matchAll(/^#\s+(\S+-\d{2,4}(?:-\d{4})?)\s/gm)].map((m) => m[1]));
    assert.deepEqual([...prix.values()].map((p) => p.source).filter((s) => !declarees.has(s)), []);
  });

  it('les 31 ingrédients embarqués dans l’application ont les mêmes prix que prix.txt', () => {
    const monde = new URL('../../donnees/monde/', import.meta.url);
    const ingredients = lireIngredients(readFileSync(new URL('ingredients.txt', monde), 'utf8'));
    const prix = lirePrix(readFileSync(new URL('prix.txt', monde), 'utf8'), new Map(ingredients.map((i) => [i.id, i])));
    const app = JSON.parse(readFileSync(new URL('../../../mobile/assets/donnees/ingredients.json', import.meta.url), 'utf8')) as Array<{ id: string; prixParUnite?: unknown }>;
    for (const i of app) assert.deepEqual(i.prixParUnite, prix.get(i.id)?.parUnite, i.id);
  });
});
