// Complète ce qui manque aux ingrédients et aux recettes collectés : nutriments et pays d'origine.
// Le fichier de l'équipe passe d'abord ; l'IA propose le reste ; le code refuse ce qui ne tient pas.
import * as z from 'zod/v4';

import { nutrimentsCoherents } from '../commun/nutriments.js';
import type { Stockage } from '../commun/stockage.js';
import type { Ingredient, Nutriments } from '../commun/types.js';
import type { DemandeJson } from '../ia/modele.js';

const SchemaNutriments = z.object({
  ingredients: z.array(z.object({
    id: z.string(), proteines: z.number(), glucides: z.number(), lipides: z.number(), fibres: z.number(),
  })),
});
const SchemaPays = z.object({ recettes: z.array(z.object({ id: z.string(), pays: z.string().nullable() })) });

const CONSIGNE_NUTRIMENTS = `Tu es diététicien. Pour chaque ingrédient, donne les grammes de protéines, glucides (sans les fibres),
lipides et fibres pour 100 g, dans l'état indiqué par ses calories (cru ou cuit). 4 × protéines + 4 × glucides + 9 × lipides
+ 2 × fibres doit donner à peu près les calories indiquées.`;
const CONSIGNE_PAYS = `Pour chaque recette, donne son pays d'origine en français (« Tunisie », « États-Unis », « Inde »…),
ou null si elle n'appartient à aucun pays.`;

const memes = (a: Partial<Nutriments> | undefined, b: Nutriments) =>
  a?.proteines === b.proteines && a?.glucides === b.glucides && a?.lipides === b.lipides && a?.fibres === b.fibres;

export async function completerNutriments(s: Stockage, table: ReadonlyMap<string, Nutriments>, demander: DemandeJson | null): Promise<{ ecrits: number; manquants: string[] }> {
  const docs = [...(await s.lire('ingredients')).entries()].map(([id, d]) => ({ ...(d as unknown as Ingredient), id }));
  const maj: [string, { nutriments: Nutriments }][] = [];
  const manquants: Ingredient[] = [];
  for (const i of docs) {
    const connu = table.get(i.id);
    if (connu) {
      if (!memes(i.nutriments, connu)) maj.push([i.id, { nutriments: connu }]);
    } else if (!i.nutriments) manquants.push(i);
  }
  for (let k = 0; demander && k < manquants.length; k += 40) {
    const lot = manquants.slice(k, k + 40);
    const r = await demander(CONSIGNE_NUTRIMENTS, lot.map((i) => `${i.id} | ${i.nom} | ${i.kcalPour100g} kcal pour 100 g`).join('\n'), SchemaNutriments).catch(() => null);
    for (const { id, ...n } of r?.ingredients ?? []) {
      const i = lot.find((x) => x.id === id);
      if (i && nutrimentsCoherents(n, i.kcalPour100g)) maj.push([id, { nutriments: n }]);
    }
  }
  if (maj.length > 0) await s.ecrire('ingredients', maj);
  const faits = new Set(maj.map(([id]) => id));
  return { ecrits: maj.length, manquants: manquants.filter((i) => !faits.has(i.id)).map((i) => i.id) };
}

/** « Tunisie », jamais une phrase ni un continent écrit en minuscules. */
const PAYS = /^\p{Lu}[\p{L}’' -]{2,30}$/u;

export async function completerPays(s: Stockage, demander: DemandeJson): Promise<number> {
  const sans = [...(await s.lire('recettes')).entries()].filter(([, d]) => d.pays === undefined && typeof d.titre === 'string');
  const maj: [string, { pays: string }][] = [];
  for (let k = 0; k < sans.length; k += 40) {
    const lot = sans.slice(k, k + 40);
    const r = await demander(CONSIGNE_PAYS, lot.map(([id, d]) => `${id} | ${d.titre} | cuisine ${d.cuisine}`).join('\n'), SchemaPays).catch(() => null);
    for (const x of r?.recettes ?? []) {
      // Pays inconnu : une chaîne vide, pour ne pas redemander chaque nuit.
      if (lot.some(([id]) => id === x.id)) maj.push([x.id, { pays: x.pays && PAYS.test(x.pays) ? x.pays : '' }]);
    }
  }
  if (maj.length > 0) await s.ecrire('recettes', maj);
  return maj.length;
}
