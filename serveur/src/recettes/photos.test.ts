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

describe('photos choisies par l’équipe', () => {
  it('lit « Titre | File:… » et « Titre | ingrédient », ignore les commentaires', async () => {
    const { lirePhotosChoisies } = await import('./photos.js');
    const choix = lirePhotosChoisies('# commentaire\nAttiéké au poisson | File:Attieke poisson.jpg\nZrir | ingrédient\n');
    assert.equal(choix.get('attieke au poisson'), 'File:Attieke poisson.jpg');
    assert.equal(choix.get('zrir'), 'ingrédient');
    assert.throws(() => lirePhotosChoisies('Zrir | une photo'), /photo choisie illisible/);
  });

  it('le fichier choisi est lu sur Commons avec son auteur et sa licence ; une licence non libre est refusée', async () => {
    const { photoFichierCommons } = await import('./sources.js');
    const reponse = (licence: string) => async () => ({
      query: {
        pages: {
          '1': {
            title: 'File:Attieke poisson.jpg',
            imageinfo: [{
              thumburl: 'https://upload.wikimedia.org/a.jpg',
              descriptionurl: 'https://commons.wikimedia.org/wiki/File:Attieke_poisson.jpg',
              extmetadata: { LicenseShortName: { value: licence }, Artist: { value: '<a>Awa</a>' } },
            }],
          },
        },
      },
    });
    const p = await photoFichierCommons(reponse('CC BY-SA 4.0'), 'File:Attieke poisson.jpg');
    assert.deepEqual(p, {
      url: 'https://upload.wikimedia.org/a.jpg',
      auteur: 'Awa',
      licence: 'CC BY-SA 4.0',
      page: 'https://commons.wikimedia.org/wiki/File:Attieke_poisson.jpg',
    });
    assert.equal(await photoFichierCommons(reponse('Copyrighted'), 'File:Attieke poisson.jpg'), null);
  });
});

describe('photos.txt', () => {
  it('se lit sans erreur, chaque titre une seule fois', async () => {
    const { lirePhotosChoisies } = await import('./photos.js');
    const texte = readFileSync(new URL('../../donnees/monde/photos.txt', import.meta.url), 'utf8');
    const lignes = texte.split('\n').filter((l) => l.trim() && !l.startsWith('#'));
    assert.equal(lirePhotosChoisies(texte).size, lignes.length);
  });
});
