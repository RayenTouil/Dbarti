// Les appels à Claude pour la semaine et pour relier les produits aux ingrédients.
import type Anthropic from '@anthropic-ai/sdk';
import { zodOutputFormat } from '@anthropic-ai/sdk/helpers/zod';
import * as z from 'zod/v4';

import type { Ingredient, Produit } from '../commun/types.js';
import { MODELES } from '../recettes/claude.js';
import { SchemaSemaine, type Choisisseur } from './composer.js';

export function choisisseurClaude(c: Anthropic): Choisisseur {
  return async (consigne) => {
    const r = await c.messages.parse({
      model: MODELES.court,
      max_tokens: 8000,
      messages: [{ role: 'user', content: consigne }],
      output_config: { format: zodOutputFormat(SchemaSemaine) },
    });
    return r.stop_reason === 'refusal' ? null : (r.parsed_output ?? null);
  };
}

const SchemaLiens = z.object({
  liens: z.array(z.object({ reference: z.string(), ingredient: z.string().nullable() })),
});

/** Relie par lots les produits que les règles n'ont pas reconnus. Un ingrédient inconnu est ignoré. */
export function relierParClaude(c: Anthropic, ingredients: Ingredient[]) {
  const ids = new Set(ingredients.map((i) => i.id));
  const liste = ingredients.map((i) => `${i.id} : ${i.nom}`).join('\n');
  return async (produits: Produit[]): Promise<Map<string, string>> => {
    const liens = new Map<string, string>();
    for (let i = 0; i < produits.length; i += 80) {
      const lot = produits.slice(i, i + 80);
      const r = await c.messages.parse({
        model: MODELES.court,
        max_tokens: 8000,
        cache_control: { type: 'ephemeral' },
        system: `Pour chaque produit de supermarché, donne l'identifiant de l'ingrédient de cuisine qu'il est,
ou null s'il n'en est pas un (produit transformé, mélange, dessert, boisson, ou ingrédient absent de la liste).
Ingrédients :\n${liste}`,
        messages: [{ role: 'user', content: lot.map((p) => `${p.reference} | ${p.libelle} | ${p.rayon}`).join('\n') }],
        output_config: { format: zodOutputFormat(SchemaLiens) },
      });
      for (const l of r.parsed_output?.liens ?? []) {
        if (l.ingredient && ids.has(l.ingredient)) liens.set(l.reference, l.ingredient);
      }
    }
    return liens;
  };
}
