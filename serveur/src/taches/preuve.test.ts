import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { contenuDuFrigo, differences, type Document } from './preuve.js';

const frigo = (...articles: [string, number, string][]): Document => ({
  fields: {
    articles: {
      arrayValue: {
        values: articles.map(([ingredient, quantite, unite]) => ({
          mapValue: { fields: { ingredient: { stringValue: ingredient }, quantite: { doubleValue: quantite }, unite: { stringValue: unite }, limite: { nullValue: null } } },
        })),
      },
    },
  },
});

describe('preuve en direct', () => {
  it('lit le document frigo de Firestore et additionne les lots du même aliment', () => {
    assert.deepEqual([...contenuDuFrigo(frigo(['tomate', 500, 'g'], ['tomate', 1000, 'g'], ['oeuf', 6, 'pièce']))], [['tomate (g)', 1500], ['oeuf (pièce)', 6]]);
    assert.equal(contenuDuFrigo({}).size, 0);
  });

  it('montre seulement ce qui a changé', () => {
    const avant = contenuDuFrigo(frigo(['tomate', 500, 'g'], ['riz', 1000, 'g']));
    const apres = contenuDuFrigo(frigo(['tomate', 1500, 'g'], ['riz', 1000, 'g'], ['oeuf', 6, 'pièce']));
    assert.deepEqual(differences(avant, apres), ['+ tomate (g) : 500 → 1500', '+ oeuf (pièce) : 0 → 6']);
    assert.deepEqual(differences(apres, avant), ['- tomate (g) : 1500 → 500', '- oeuf (pièce) : 6 → 0']);
  });
});
