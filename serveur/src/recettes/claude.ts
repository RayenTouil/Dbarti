// Appels à Claude. La clé vient de l'environnement (ANTHROPIC_API_KEY), jamais du code.
import Anthropic from '@anthropic-ai/sdk';
import { zodOutputFormat } from '@anthropic-ai/sdk/helpers/zod';

import type { Ingredient } from '../commun/types.js';
import { consigneExtraction, SchemaExtrait, type Extracteur, type Extrait } from './extraction.js';

/** Modèles, modifiables sans toucher au code (variables d'environnement). */
export const MODELES = {
  /** Extraction des recettes et choix des menus : beaucoup d'appels, le moins cher. */
  court: process.env.DBARTI_MODELE_COURT ?? 'claude-haiku-5-5',
  /** Recherche des recettes du jour sur le web (outil de recherche web). */
  recherche: process.env.DBARTI_MODELE_RECHERCHE ?? 'claude-sonnet-5-5',
};

export function client(): Anthropic {
  return new Anthropic({ maxRetries: 3 });
}

/** Extracteur réel : une recette par appel, la liste des ingrédients mise en cache. */
export function extracteurClaude(c: Anthropic = client()): Extracteur {
  return async (texte: string, ingredients: Ingredient[]): Promise<Extrait | null> => {
    const r = await c.messages.parse({
      model: MODELES.court,
      max_tokens: 8000,
      cache_control: { type: 'ephemeral' },
      system: consigneExtraction(ingredients),
      messages: [{ role: 'user', content: `<recette>\n${texte.slice(0, 30000)}\n</recette>` }],
      output_config: { format: zodOutputFormat(SchemaExtrait) },
    });
    if (r.stop_reason === 'refusal' || r.stop_reason === 'max_tokens') return null;
    return r.parsed_output ?? null;
  };
}
