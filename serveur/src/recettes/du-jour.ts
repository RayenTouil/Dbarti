// Chaque jour : Claude cherche sur le web des recettes du monde entier qui ne sont pas encore dans la base.
// Il lit les pages (outils de recherche et de lecture web d'Anthropic) et rend leur texte avec l'adresse.
// Ce texte sert seulement à l'extraction : les étapes sont réécrites, aucune photo n'est copiée.
import type Anthropic from '@anthropic-ai/sdk';

import { MODELES } from './claude.js';

export interface Trouvee {
  url: string;
  nom: string;
  texte: string;
}

export type Chercheur = (dejaConnues: string[], nombre: number) => Promise<Trouvee[]>;

export function consigneRecherche(dejaConnues: string[], nombre: number): string {
  return `Cherche sur le web ${nombre} recettes de plats du monde entier, faciles à cuisiner en Tunisie
(ingrédients vendus en supermarché), variées : petit-déjeuner, plats, soupes, salades.
Ne propose pas ces plats, déjà dans notre base : ${dejaConnues.slice(-400).join(', ')}.
Prends des sites de cuisine sérieux. Pour chaque recette, lis la page, puis note son adresse,
le nom du site, et le texte de la recette : ingrédients avec quantités, et étapes.
Termine ta réponse par un seul bloc \`\`\`json contenant un tableau :
[{"url": "...", "nom": "nom du site", "texte": "ingrédients et étapes"}]`;
}

/** Lit le bloc JSON final de la réponse ; ignore tout le reste. */
export function lireTrouvees(texte: string): Trouvee[] {
  const bloc = /```json\s*([\s\S]*?)```/.exec(texte)?.[1] ?? texte.slice(texte.indexOf('['), texte.lastIndexOf(']') + 1);
  try {
    const l = JSON.parse(bloc) as unknown;
    if (!Array.isArray(l)) return [];
    return l.filter(
      (x): x is Trouvee =>
        typeof x?.url === 'string' && /^https?:\/\//.test(x.url) && typeof x?.texte === 'string' && x.texte.length > 80,
    ).map((x) => ({ url: x.url, nom: typeof x.nom === 'string' ? x.nom : new URL(x.url).host, texte: x.texte }));
  } catch {
    return [];
  }
}

export function chercheurClaude(c: Anthropic): Chercheur {
  return async (dejaConnues, nombre) => {
    const messages: Anthropic.Beta.BetaMessageParam[] = [{ role: 'user', content: consigneRecherche(dejaConnues, nombre) }];
    for (let tour = 0; tour < 6; tour++) {
      const r = await c.beta.messages.create({
        model: MODELES.recherche,
        max_tokens: 32000,
        betas: ['server-side-fallback-2026-07-01'],
        fallbacks: 'default',
        tools: [
          { type: 'web_search_20260209', name: 'web_search', max_uses: 10 },
          { type: 'web_fetch_20260209', name: 'web_fetch', max_uses: 10 },
        ],
        messages,
      });
      if (r.stop_reason === 'pause_turn') {
        // La recherche continue côté serveur : on renvoie la réponse telle quelle.
        messages.push({ role: 'assistant', content: r.content });
        continue;
      }
      if (r.stop_reason === 'refusal') return [];
      const texte = r.content.flatMap((b) => (b.type === 'text' ? [b.text] : [])).join('\n');
      return lireTrouvees(texte).slice(0, nombre);
    }
    return [];
  };
}
