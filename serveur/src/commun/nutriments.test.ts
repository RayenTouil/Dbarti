import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { describe, it } from 'node:test';

import { lireIngredients } from '../recettes/monde.js';
import { kcalDesNutriments, lireNutriments, nutrimentsCoherents } from './nutriments.js';

const lire = (nom: string) => readFileSync(new URL(`../../donnees/monde/${nom}`, import.meta.url), 'utf8');

describe('nutriments', () => {
  it('lit plusieurs ingrédients par ligne ; refuse une ligne incomplète ou un doublon', () => {
    const t = lireNutriments('# note\nriz, riz-basmati | 7 | 78 | 0.7 | 1.3\n');
    assert.deepEqual(t.get('riz-basmati'), { proteines: 7, glucides: 78, lipides: 0.7, fibres: 1.3 });
    assert.throws(() => lireNutriments('riz | 7 | 78 | 0.7'), /illisibles/);
    assert.throws(() => lireNutriments('riz | 7 | 78 | 1 | 1\nriz | 7 | 78 | 1 | 1'), /double/);
  });

  it('une valeur inventée qui contredit les calories est refusée', () => {
    assert.equal(nutrimentsCoherents({ proteines: 24, glucides: 0, lipides: 2.6, fibres: 0 }, 120), true);
    assert.equal(nutrimentsCoherents({ proteines: 60, glucides: 0, lipides: 20, fibres: 0 }, 120), false);
    assert.equal(nutrimentsCoherents({ proteines: 60, glucides: 60, lipides: 0, fibres: 0 }, 480), false);
  });

  it('chaque ingrédient de l’équipe a des nutriments qui vont avec ses calories', () => {
    const table = lireNutriments(lire('nutriments.txt'));
    const ingredients = lireIngredients(lire('ingredients.txt'));
    assert.deepEqual(ingredients.filter((i) => !table.has(i.id)).map((i) => i.id), []);
    // La vanille : extrait dans l'alcool, quelques grammes par recette.
    const faux = ingredients.filter((i) => i.id !== 'vanille' && !nutrimentsCoherents(table.get(i.id)!, i.kcalPour100g));
    assert.deepEqual(faux.map((i) => `${i.id} ${i.kcalPour100g} ≠ ${Math.round(kcalDesNutriments(table.get(i.id)!))}`), []);
  });
});
