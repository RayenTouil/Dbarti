import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import * as z from 'zod/v4';

import { configIA, demandeur, lireJson } from './modele.js';
import { relierParIA } from './taches.js';

const reponse = (contenu: string, status = 200) =>
  new Response(JSON.stringify({ choices: [{ message: { content: contenu } }] }), { status, headers: { 'retry-after': '0' } });

const Schema = z.object({ plat: z.string(), portions: z.number() });

describe('IA gratuite (API compatible OpenAI)', () => {
  it('choisit Groq si la clé existe, Ollama sur demande, sinon rien', () => {
    assert.equal(configIA({ GROQ_API_KEY: 'k' })?.nom, 'Groq');
    assert.equal(configIA({ DBARTI_IA: 'ollama' })?.url, 'http://localhost:11434/v1');
    assert.equal(configIA({}), null);
  });

  it('envoie le schéma, lit le JSON même entouré de texte ou de réflexion', async () => {
    const corps: string[] = [];
    const d = demandeur({ nom: 'test', url: 'http://ia', modele: 'm' }, async (_, init) => {
      corps.push(String(init.body));
      return reponse('<think>…</think>Voici :\n```json\n{"plat":"Ojja","portions":2}\n```');
    });
    assert.deepEqual(await d('Extrais', 'texte', Schema), { plat: 'Ojja', portions: 2 });
    assert.match(corps[0]!, /json_object/);
    assert.match(corps[0]!, /portions/);
  });

  it('réponse invalide : un second essai avec l’erreur ; puis null', async () => {
    const corps: string[] = [];
    const d = demandeur({ nom: 'test', url: 'http://ia', modele: 'm' }, async (_, init) => {
      corps.push(String(init.body));
      return reponse('{"plat":"Ojja"}');
    });
    assert.equal(await d('Extrais', 'texte', Schema), null);
    assert.equal(corps.length, 2);
    assert.match(corps[1]!, /refusée/);
  });

  it('limite gratuite (429) : attend puis recommence', async () => {
    let n = 0;
    const d = demandeur({ nom: 'test', url: 'http://ia', modele: 'm' }, async () => (++n === 1 ? reponse('', 429) : reponse('{"plat":"Ojja","portions":4}')), 0);
    assert.deepEqual(await d('Extrais', 'texte', Schema), { plat: 'Ojja', portions: 4 });
  });

  it('lireJson ignore ce qui entoure l’objet', () => {
    assert.deepEqual(lireJson('ok {"a":1} fin'), { a: 1 });
  });

  it('relier des produits : seulement les identifiants connus, et seulement les produits du lot', async () => {
    const relier = relierParIA(async () => ({ liens: [{ reference: '1', ingredient: 'riz' }, { reference: '2', ingredient: 'inconnu' }, { reference: '9', ingredient: 'riz' }] }) as never,
      [{ id: 'riz', nom: 'Riz', rayon: 'Épicerie', kcalPour100g: 350 }]);
    const l = await relier([1, 2].map((i) => ({ reference: `${i}`, libelle: 'x', conditionnement: '1 kg', prixDT: 1, rayon: 'r', categories: [], disponible: true, ingredient: null })));
    assert.deepEqual([...l], [['1', 'riz']]);
  });
});
