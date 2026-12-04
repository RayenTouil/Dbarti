// IA gratuite pour les tâches de la nuit : un modèle libre par une API « compatible OpenAI ».
// - Groq (offre gratuite, compte sans carte) : DBARTI_IA=groq et GROQ_API_KEY.
// - Ollama (modèle libre sur l'ordinateur ou sur GitHub Actions, sans compte) : DBARTI_IA=ollama.
import * as z from 'zod/v4';

export interface ConfigIA {
  nom: string;
  url: string;
  cle?: string;
  modele: string;
}

/** Configuration lue dans l'environnement, ou null si aucune IA n'est configurée. */
export function configIA(env: NodeJS.ProcessEnv = process.env): ConfigIA | null {
  const choix = env.DBARTI_IA ?? (env.GROQ_API_KEY ? 'groq' : undefined);
  if (choix === 'groq' && env.GROQ_API_KEY) {
    return { nom: 'Groq', url: 'https://api.groq.com/openai/v1', cle: env.GROQ_API_KEY, modele: env.DBARTI_IA_MODELE ?? 'openai/gpt-oss-120b' };
  }
  if (choix === 'ollama') {
    return { nom: 'Ollama', url: env.DBARTI_OLLAMA_URL ?? 'http://localhost:11434/v1', modele: env.DBARTI_IA_MODELE ?? 'qwen3:4b' };
  }
  return null;
}

/** Demande une réponse JSON qui suit [schema] ; null si l'IA n'y arrive pas (deux essais). */
export type DemandeJson = <T>(systeme: string, texte: string, schema: z.ZodType<T>) => Promise<T | null>;

type Envoyer = (url: string, init: RequestInit) => Promise<Response>;

const attendre = (ms: number) => new Promise((r) => setTimeout(r, ms));

export function lireJson(texte: string): unknown {
  const sansBalises = texte.replace(/<think>[\s\S]*?<\/think>/g, '').replace(/```(?:json)?/g, '');
  const debut = sansBalises.indexOf('{');
  return JSON.parse(sansBalises.slice(debut, sansBalises.lastIndexOf('}') + 1));
}

export function demandeur(c: ConfigIA, envoyer: Envoyer = fetch, pauseMs = 20_000): DemandeJson {
  return async <T>(systeme: string, texte: string, schema: z.ZodType<T>): Promise<T | null> => {
    const consigne = `${systeme}\n\nRéponds seulement avec un objet JSON valide qui suit ce schéma JSON :\n${JSON.stringify(z.toJSONSchema(schema))}`;
    let erreur = '';
    for (let essai = 0; essai < 4; essai++) {
      const r = await envoyer(`${c.url}/chat/completions`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', ...(c.cle ? { Authorization: `Bearer ${c.cle}` } : {}) },
        body: JSON.stringify({
          model: c.modele,
          temperature: 0.2,
          response_format: { type: 'json_object' },
          // Qwen 3 « réfléchit » longuement avant de répondre : sur un processeur sans carte
          // graphique, ce sont des minutes par recette. Avec Ollama, on lui demande de répondre directement.
          ...(c.nom === 'Ollama' ? { reasoning_effort: 'none' } : {}),
          messages: [
            { role: 'system', content: consigne },
            {
              role: 'user',
              content: `${erreur ? `${texte}\n\nTa réponse précédente était refusée : ${erreur}` : texte}${c.nom === 'Ollama' ? '\n/no_think' : ''}`,
            },
          ],
        }),
      });
      if (r.status === 429) {
        // Limite gratuite par minute : on attend comme le service le demande.
        await attendre(Number(r.headers.get('retry-after') ?? 0) * 1000 || pauseMs);
        continue;
      }
      if (!r.ok) throw new Error(`${c.nom} a répondu ${r.status}`);
      const contenu = ((await r.json()) as { choices?: Array<{ message?: { content?: string } }> }).choices?.[0]?.message?.content ?? '';
      try {
        const lu = schema.safeParse(lireJson(contenu));
        if (lu.success) return lu.data;
        erreur = lu.error.issues.slice(0, 3).map((i) => `${i.path.join('.')} : ${i.message}`).join(' ; ');
      } catch {
        erreur = 'ce n’était pas du JSON';
      }
      if (essai >= 1) return null;
    }
    return null;
  };
}
