import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { describe, it } from 'node:test';

import { normaliser } from '../commun/correspondance.js';
import { StockageMemoire } from '../commun/stockage.js';
import type { DemandeJson } from '../ia/modele.js';
import { completerNutriments, completerPays } from './completer.js';
import { doublonDe, memeTitre, similitude } from './doublons.js';
import { faireLeMenage, lireRetirees } from './menage.js';
import { lireIngredients, lireRecettes } from './monde.js';

const dossier = new URL('../../donnees/monde/', import.meta.url);
const lire = (nom: string) => readFileSync(new URL(nom, dossier), 'utf8');

describe('doublons', () => {
  const ingredients = new Map(lireIngredients(lire('ingredients.txt')).map((i) => [i.id, i]));
  const toutes = readdirSync(dossier).filter((f) => f.startsWith('recettes-')).flatMap((f) => lireRecettes(lire(f), ingredients).recettes);
  const plat = (titre: string) => toutes.find((r) => r.titre === titre)!;

  it('même plat sous un autre nom ; deux risottos différents ne sont pas des doublons', () => {
    assert.ok(similitude(plat('Ojja aux merguez'), plat('Shakshouka aux merguez'), ingredients) >= 0.9);
    assert.ok(similitude(plat('Risotto aux champignons'), plat('Risotto aux petits pois'), ingredients) < 0.9);
    assert.equal(memeTitre('Baingan bharta', 'Baingan Bartha'), true);
    assert.equal(memeTitre('Chili con carne', 'Chili sin carne'), false);
    assert.equal(memeTitre('Tacos de poisson', 'Amok de poisson'), false);
  });

  it('une recette de la nuit identique à une recette connue est reconnue', () => {
    const ojja = { titre: 'Oeufs tunisiens aux saucisses', lignes: plat('Ojja aux merguez').lignes };
    assert.match(doublonDe(ojja, toutes, ingredients)!.titre, /^(Ojja|Shakshouka) aux merguez$/);
    assert.equal(doublonDe({ titre: 'Plat inconnu', lignes: [{ ingredient: 'kiwi', quantite: 3, unite: 'pièce' }] }, toutes, ingredients), undefined);
  });

  it('chaque doublon retiré renvoie vers un plat qui reste', () => {
    const retirees = lireRetirees(lire('retirees.txt'));
    const depart = JSON.parse(readFileSync(new URL('../../../mobile/assets/donnees/recettes.json', import.meta.url), 'utf8')) as { titre: string }[];
    const titres = new Set([...toutes, ...depart].map((r) => normaliser(r.titre)));
    for (const [titre, raison] of retirees) {
      const original = /^même plat que (.+)$/.exec(raison)?.[1];
      if (!original) continue;
      assert.ok(titres.has(normaliser(original)), `${titre} : « ${original} » n’existe pas`);
      assert.ok(!retirees.has(normaliser(original)), `${titre} : « ${original} » est aussi retiré`);
    }
  });
});

describe('ménage de la nuit', () => {
  it('retire, remet en ligne et range les plats tunisiens, sans toucher au reste', async () => {
    const s = new StockageMemoire();
    await s.ecrire('ingredients', [['oeuf', { aVerifier: false }], ['kiwi', { aVerifier: true }]]);
    await s.ecrire('recettes', [
      ['a', { titre: 'Sauce au fromage', statut: 'a_verifier', cuisine: 'Française' }],
      ['b', { titre: 'Ojja', statut: 'retiree', cuisine: 'Orientale', pays: 'Tunisie', lignes: [{ ingredient: 'oeuf' }] }],
      ['c', { titre: 'Risotto', statut: 'a_verifier', cuisine: 'Italienne', pays: 'Italie' }],
    ]);
    assert.equal(await faireLeMenage(s, lireRetirees('Sauce au fromage | sauce')), 2);
    const docs = await s.lire('recettes');
    assert.equal(docs.get('a')!.statut, 'retiree');
    assert.equal(docs.get('b')!.statut, 'verifiee');
    assert.equal(docs.get('b')!.cuisine, 'Tunisienne');
    assert.equal(await faireLeMenage(s, lireRetirees('Sauce au fromage | sauce')), 0);
  });

  it('nutriments : fichier d’abord, puis IA vérifiée ; pays : jamais une phrase', async () => {
    const s = new StockageMemoire();
    await s.ecrire('ingredients', [
      ['riz', { nom: 'Riz', kcalPour100g: 350 }], ['teff', { nom: 'Teff', kcalPour100g: 350 }], ['faux', { nom: 'Faux', kcalPour100g: 50 }],
    ]);
    await s.ecrire('recettes', [['x', { titre: 'Injera' }], ['y', { titre: 'Toast' }], ['z', { titre: 'Pho', pays: 'Vietnam' }]]);
    const ia = (async (systeme: string) => systeme.includes('diététicien')
      ? { ingredients: [{ id: 'teff', proteines: 13, glucides: 65, lipides: 2.4, fibres: 8 }, { id: 'faux', proteines: 90, glucides: 0, lipides: 0, fibres: 0 }, { id: 'invente', proteines: 1, glucides: 1, lipides: 1, fibres: 1 }] }
      : { recettes: [{ id: 'x', pays: 'Éthiopie' }, { id: 'y', pays: 'on ne sait pas vraiment' }, { id: 'z', pays: 'Laos' }] }) as unknown as DemandeJson;
    const r = await completerNutriments(s, new Map([['riz', { proteines: 7, glucides: 78, lipides: 0.7, fibres: 1.3 }]]), ia);
    assert.deepEqual(r, { ecrits: 2, manquants: ['faux'] });
    assert.ok(!(await s.lire('ingredients')).has('invente'));
    assert.equal(await completerPays(s, ia), 2);
    const docs = await s.lire('recettes');
    assert.deepEqual(['x', 'y', 'z'].map((id) => docs.get(id)!.pays), ['Éthiopie', '', 'Vietnam']);
  });
});
