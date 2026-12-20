import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { StockageMemoire } from '../commun/stockage.js';
import type { Ingredient } from '../commun/types.js';
import { Bibliotheque } from './bibliotheque.js';
import { ajouterDepuisWikibooks, melanger } from './lot.js';
import { construireRecette, type Extrait } from './extraction.js';
import { nettoyerWikitexte, pagesWikibooks, photoCommons, ressemblance, telechargerJson } from './sources.js';

const connus = new Map<string, Ingredient>([
  ['oeuf', { id: 'oeuf', nom: 'Œufs', rayon: 'Crèmerie', kcalPour100g: 145, allergenes: ['oeufs'], categorie: 'oeuf', grammesParPiece: 55 }],
  ['tomate', { id: 'tomate', nom: 'Tomates', rayon: 'Fruits et légumes', kcalPour100g: 18, categorie: 'vegetal' }],
]);

const shakshuka = (autre: Partial<Extrait> = {}): Extrait => ({
  estUneRecette: true,
  titre: 'Chakchouka aux œufs',
  cuisine: 'Orientale',
  pays: 'Tunisie',
  nature: 'plat',
  typesRepas: ['petitDejeuner', 'diner'],
  tempsPreparationMin: 25,
  portions: 2,
  equipements: ['plaque', 'poele'],
  lignes: [
    { ingredientConnu: 'oeuf', nouveau: null, quantite: 4, unite: 'pièce' },
    { ingredientConnu: 'tomate', nouveau: null, quantite: 400, unite: 'g' },
    {
      ingredientConnu: null,
      nouveau: { nom: 'Pain au sésame', rayon: 'Boulangerie', kcalPour100g: 270, allergenes: [], categorie: 'vegetal', grammesParPiece: 60, nutriments: { proteines: 9, glucides: 48, lipides: 4, fibres: 3 } },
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
    assert.equal(r.recette.cuisine, 'Tunisienne');
    assert.equal(r.nouveaux[0]!.nutriments!.proteines, 9);
    assert.deepEqual(r.recette.etapes[0], { ordre: 1, instruction: 'Faites cuire les tomates.', dureeMinuteur: 10 });
  });

  it('refuse ce qui n’est pas une recette, ou des calories impossibles', () => {
    assert.equal(construireRecette(shakshuka({ estUneRecette: false }), source, connus, 'w'), null);
    assert.equal(construireRecette(shakshuka({ nature: 'autre' }), source, connus, 'w'), null); // une sauce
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
      query: { pages: { 1: { title: 'File:Shakshuka in a pan.jpg', imageinfo: [{ thumburl: 'https://upload.wikimedia.org/x.jpg', descriptionurl: 'https://commons/x', extmetadata: { LicenseShortName: { value: 'CC BY-SA 4.0' }, Artist: { value: '<a>Ali</a>' } } }] } } },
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

  it('photo : le nom du fichier doit parler de l’aliment cherché', async () => {
    const libre = (url: string) => [{ thumburl: url, descriptionurl: url, extmetadata: { LicenseShortName: { value: 'CC BY-SA 4.0' } } }];
    const t = async () => ({ query: { pages: {
      1: { index: 1, title: 'File:India - Varanasi green peas.jpg', imageinfo: libre('petits-pois') },
      2: { index: 2, title: 'File:Ordinary chickpeas in a bowl.jpg', imageinfo: libre('pois-chiches') },
    } } });
    assert.equal((await photoCommons(t, 'chickpeas'))?.url, 'pois-chiches');
    assert.equal(await photoCommons(t, 'merguez sausages'), null);
    assert.equal(ressemblance('merguez sausages', 'File:Traditional Algerian sausages Merguez.jpg'), 1);
    assert.equal(ressemblance('Crème brûlée', 'File:Creme brulee.jpg'), 1);
  });

  it('téléchargement : attend et réessaie quand le site demande de ralentir (429)', async () => {
    const attentes: number[] = [];
    let n = 0;
    const envoyer = (async () => (++n < 3
      ? new Response('', { status: 429, headers: n === 1 ? { 'retry-after': '7' } : {} })
      : Response.json({ ok: true }))) as typeof fetch;
    const t = telechargerJson('test', envoyer, async (ms) => { attentes.push(ms); });
    assert.deepEqual(await t('https://commons.wikimedia.org/x'), { ok: true });
    assert.deepEqual(attentes, [7000, 60000]);
    // « Trop occupé » n'est pas « aucune photo » : on réessaie, puis c'est une erreur.
    const reponses = ['{"error":{"code":"cirrussearch-too-busy-error"}}', '{"query":{}}'];
    const occupe = telechargerJson('test', (async () => new Response(reponses.shift() ?? '{"error":{"code":"badtoken"}}')) as typeof fetch, async () => {});
    assert.deepEqual(await occupe('https://exemple.invalid'), { query: {} });
    await assert.rejects(occupe('https://exemple.invalid'), /badtoken/);
    const jamais = telechargerJson('test', (async () => new Response('', { status: 404 })) as typeof fetch, async () => {});
    await assert.rejects(jamais('https://commons.wikimedia.org/x'), /404/);
  });

  it('recettes du jour : un mélange différent chaque jour, toujours le même pour un jour donné', () => {
    const pages = Array.from({ length: 50 }, (_, i) => `Cookbook:${i}`);
    assert.deepEqual(melanger(pages, '2026-12-05'), melanger(pages, '2026-12-05'));
    assert.notDeepEqual(melanger(pages, '2026-12-05'), melanger(pages, '2026-12-06'));
    assert.equal(new Set(melanger(pages, '2026-12-05')).size, 50);
  });

  it('lot Wikibooks : s’arrête après le nombre voulu, saute les pages déjà lues', async () => {
    const s = new StockageMemoire();
    await s.ecrire('ingredients', [...connus].map(([id, i]) => [id, { ...i }] as const));
    const b = await Bibliotheque.ouvrir(s);
    let n = 0;
    const t = async (url: string) =>
      url.includes('categorymembers')
        ? { query: { categorymembers: ['A', 'B', 'C'].map((x) => ({ title: `Cookbook:${x}` })) } }
        : { query: { pages: { 1: { title: 'x', revisions: [{ slots: { main: { '*': 'texte '.repeat(60) } } }] } } } };
    // Trois plats vraiment différents : un même plat sous un autre titre serait refusé.
    const lignes = shakshuka().lignes;
    const plats = [[lignes[0]!], [{ ...lignes[1]!, quantite: 2000 }], lignes];
    const extraire = async () => shakshuka({ titre: `Plat ${++n}`, lignes: plats[n - 1]! });
    assert.deepEqual(await ajouterDepuisWikibooks(b, extraire, t, { max: 2, pauseMs: 0 }), { ajoutee: 2, 'deja-connue': 0, 'pas-une-recette': 0, erreur: 0 });
    assert.equal((await ajouterDepuisWikibooks(b, extraire, t, { max: 5, pauseMs: 0 })).ajoutee, 1);
  });
});
