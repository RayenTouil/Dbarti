import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { jugePhoto, premiereBonnePhoto } from './vision.js';

const config = { nom: 'Groq', url: 'https://ia.invalid/v1', cle: 'k', modele: 'm' };
const photo = (url: string) => ({ url, auteur: 'A', licence: 'CC0', page: 'p' });
const reponse = (contenu: string, status = 200) => (async () => Response.json({ choices: [{ message: { content: contenu } }] }, { status })) as typeof fetch;

describe('photos regardées par l’IA', () => {
  it('accepte le bon plat, refuse le mauvais plat et la photo peu appétissante', async () => {
    const juge = (c: string, s?: number) => jugePhoto(config, 'v', reponse(c, s))('Lablabi', 'https://x/a.jpg');
    assert.equal(await juge('{"montreLePlat": true, "appetissante": 8}'), true);
    assert.equal(await juge('{"montreLePlat": false, "appetissante": 9}'), false);
    assert.equal(await juge('{"montreLePlat": true, "appetissante": 3}'), false);
  });

  it('modèle en panne ou réponse illisible : pas d’avis, on réessaiera', async () => {
    assert.equal(await jugePhoto(config, 'v', reponse('', 429))('Lablabi', 'u'), null);
    assert.equal(await jugePhoto(config, 'v', reponse('je ne sais pas'))('Lablabi', 'u'), null);
  });

  it('garde la première photo acceptée', async () => {
    const r = await premiereBonnePhoto('Lablabi', [photo('a'), photo('b'), photo('c')], async (_, u) => u === 'b');
    assert.equal(r.photo?.url, 'b');
    assert.deepEqual(await premiereBonnePhoto('Lablabi', [photo('a')], async () => null), { photo: null, attente: true });
  });
});
