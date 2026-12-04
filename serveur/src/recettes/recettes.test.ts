import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { StockageMemoire } from '../commun/stockage.js';
import type { Ingredient } from '../commun/types.js';
import { Bibliotheque } from './bibliotheque.js';
import { lireTrouvees } from './du-jour.js';
import { construireRecette, type Extrait } from './extraction.js';
import { nettoyerWikitexte, pagesWikibooks, photoCommons } from './sources.js';

const connus = new Map<string, Ingredient>([
  ['oeuf', { id: 'oeuf', nom: 'Œufs', rayon: 'Crèmerie', kcalPour100g: 145, allergenes: ['oeufs'], categorie: 'oeuf', grammesParPiece: 55 }],
  ['tomate', { id: 'tomate', nom: 'Tomates', rayon: 'Fruits et légumes', kcalPour100g: 18, categorie: 'vegetal' }],
]);

const shakshuka = (autre: Partial<Extrait> = {}): Extrait => ({
  estUneRecette: true,
  titre: 'Chakchouka aux œufs',
  cuisine: 'Orientale',
  typesRepas: ['petitDejeuner', 'diner'],
  tempsPreparationMin: 25,
  portions: 2,
  equipements: ['plaque', 'poele'],
  lignes: [
    { ingredientConnu: 'oeuf', nouveau: null, quantite: 4, unite: 'pièce' },
    { ingredientConnu: 'tomate', nouveau: null, quantite: 400, unite: 'g' },
    {
      ingredientConnu: null,
      nouveau: { nom: 'Pain au sésame', rayon: 'Boulangerie', kcalPour100g: 270, allergenes: [], categorie: 'vegetal', grammesParPiece: 60 },
      quantite: 1,
      unite: 'pièce',
    },
  ],
  etapes: [{ instruction: 'Faites cuire les tomates.', dureeMinuteur: 10 }, { instruction: 'Ajoutez les œufs.', dureeMinuteur: null }],
  nomPourPhoto: 'shakshuka',
  ...autre,
});

const source = { nom: 'Wikibooks', url: 'https://en.wikibooks.org/wiki/Cookbook:Shakshouka', licence: 'CC BY-SA 4.0' };

describe('construction d’une recette', () => {
  it('nouvel ingrédient : allergènes complétés par le code, recette « à vérifier », calories calculées', () => {
    const r = construireRecette(shakshuka(), source, connus, 'w')!;
    assert.equal(r.recette.id, 'w-chakchouka-aux-oeufs');
    assert.deepEqual(r.nouveaux[0]!.allergenes, ['gluten', 'sesame']); // l'IA avait mis []
    assert.equal(r.nouveaux[0]!.aVerifier, true);
    assert.equal(r.recette.statut, 'a_verifier');
    assert.equal(r.recette.kcalParPortion, 280); // (4×55×1,45 + 400×0,18 + 60×2,7) / 2 = 276,5 → 280
    assert.deepEqual(r.recette.regimesCompatibles, ['vegetarien']);
    assert.deepEqual(r.recette.etapes[0], { ordre: 1, instruction: 'Faites cuire les tomates.', dureeMinuteur: 10 });
  });

  it('refuse ce qui n’est pas une recette, ou des calories impossibles', () => {
    assert.equal(construireRecette(shakshuka({ estUneRecette: false }), source, connus, 'w'), null);
    const enorme = shakshuka({ lignes: [{ ingredientConnu: 'tomate', nouveau: null, quantite: 100000, unite: 'g' }] });
    assert.equal(construireRecette(enorme, source, connus, 'w'), null);
  });
});

describe('bibliothèque', () => {
  it('ajoute la recette, ses ingrédients et sa photo libre ; ignore la même source ensuite', async () => {
    const s = new StockageMemoire();
    await s.ecrire('ingredients', [...connus].map(([id, i]) => [id, { ...i }] as const));
    const b = await Bibliotheque.ouvrir(s);
    const photo = async () => ({
      query: { pages: { 1: { imageinfo: [{ thumburl: 'https://upload.wikimedia.org/x.jpg', descriptionurl: 'https://commons/x', extmetadata: { LicenseShortName: { value: 'CC BY-SA 4.0' }, Artist: { value: '<a>Ali</a>' } } }] } } },
    });
    assert.equal(await b.ajouter('texte', source, 'w', async () => shakshuka(), photo), 'ajoutee');
    const r = s.collections.get('recettes')!.get('w-chakchouka-aux-oeufs')!;
    assert.equal(r.photoUrl, 'https://upload.wikimedia.org/x.jpg');
    assert.deepEqual(r.photo, { auteur: 'Ali', licence: 'CC BY-SA 4.0', page: 'https://commons/x' });
    assert.ok(s.collections.get('ingredients')!.has('pain-au-sesame'));
    assert.equal(await b.ajouter('texte', source, 'w', async () => shakshuka()), 'deja-connue');
    assert.equal(await b.ajouter('texte', { ...source, url: 'https://autre' }, 'j', async () => shakshuka()), 'deja-connue');
  });
});

describe('sources', () => {
  it('Wikibooks : toutes les pages « Cookbook: », page après page', async () => {
    const appels: string[] = [];
    const t = async (url: string) => {
      appels.push(url);
      return appels.length === 1
        ? { query: { categorymembers: [{ title: 'Cookbook:Couscous' }, { title: 'Category:Soups' }] }, continue: { cmcontinue: 'x' } }
        : { query: { categorymembers: [{ title: 'Cookbook:Shakshouka' }] } };
    };
    assert.deepEqual(await pagesWikibooks(t), ['Cookbook:Couscous', 'Cookbook:Shakshouka']);
    assert.match(appels[1]!, /cmcontinue=x/);
  });

  it('texte du wiki nettoyé', () => {
    assert.equal(nettoyerWikitexte("{{recipe}}'''Shakshouka''' with [[Cookbook:Egg|eggs]] [[Category:Recipes]]"), 'Shakshouka with eggs');
  });

  it('photo : seulement une licence libre', async () => {
    const t = async () => ({ query: { pages: { 1: { imageinfo: [{ thumburl: 'u', descriptionurl: 'd', extmetadata: { LicenseShortName: { value: 'All rights reserved' } } }] } } } });
    assert.equal(await photoCommons(t, 'shakshuka'), null);
  });

  it('recettes du jour : lit le bloc JSON final, ignore les entrées invalides', () => {
    const texte = 'J’ai trouvé…\n```json\n[{"url":"https://exemple.com/a","nom":"Exemple","texte":"' + 'x'.repeat(100) + '"},{"url":"pas une url","texte":"y"}]\n```';
    assert.deepEqual(lireTrouvees(texte).map((x) => x.url), ['https://exemple.com/a']);
    assert.deepEqual(lireTrouvees('rien'), []);
  });
});
