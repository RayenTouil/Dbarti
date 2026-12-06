import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { StockageMemoire } from '../commun/stockage.js';
import { mettreAJourLesRoles } from './roles.js';

describe('rôles écrits dans la base', () => {
  it('donne un rôle aux recettes qui n’en ont pas, corrige les faux, ne touche pas aux justes', async () => {
    const s = new StockageMemoire();
    await s.ecrire('recettes', [
      ['a', { titre: 'Salade méchouia', typesRepas: ['dejeuner', 'diner'], kcalParPortion: 180 }],
      ['b', { titre: 'Lablabi', typesRepas: ['dejeuner', 'diner'], kcalParPortion: 430, role: 'soupe' }],
      ['c', { titre: 'Couscous au poulet', typesRepas: ['dejeuner', 'diner'], kcalParPortion: 700, role: 'plat' }],
    ]);
    s.ecritures = 0;
    const exceptions = new Map([['lablabi', 'plat' as const]]);

    const changes = await mettreAJourLesRoles(s, exceptions);

    const docs = await s.lire('recettes');
    assert.equal(docs.get('a')!.role, 'entree');
    assert.equal(docs.get('b')!.role, 'plat');
    assert.equal(docs.get('c')!.role, 'plat');
    assert.equal(changes, 2);
  });

  it('ignore un document sans titre au lieu de planter', async () => {
    const s = new StockageMemoire();
    await s.ecrire('recettes', [['x', { typesRepas: ['diner'] }]]);
    assert.equal(await mettreAJourLesRoles(s, new Map()), 0);
  });
});
