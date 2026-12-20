// Un modèle qui voit (Groq, offre gratuite) regarde chaque photo collectée : montre-t-elle bien le
// plat, est-elle appétissante ? Une photo refusée est remplacée avant que l'application l'affiche.
import * as z from 'zod/v4';

import type { Photo } from '../recettes/photos.js';
import { lireJson, type ConfigIA } from './modele.js';

const SchemaAvis = z.object({ montreLePlat: z.boolean(), appetissante: z.number() });

/** Vrai si la photo convient, faux sinon, null si le modèle n'a pas répondu (on réessaiera). */
export type JugePhoto = (titre: string, url: string) => Promise<boolean | null>;

/** Modèles qui lisent les images : console.groq.com/docs/vision */
export const modeleVision = (env: NodeJS.ProcessEnv = process.env) => env.DBARTI_IA_VISION ?? 'qwen/qwen3.8-27b';

export function jugePhoto(c: ConfigIA, modele = modeleVision(), envoyer: typeof fetch = fetch): JugePhoto {
  return async (titre, url) => {
    const question = `Cette photo illustre la recette « ${titre} » dans une application de cuisine.
Réponds seulement en JSON : {"montreLePlat": true ou false, "appetissante": note de 0 à 10}.
montreLePlat est vrai seulement si on voit ce plat cuisiné, prêt à manger (pas un magasin, une personne, un emballage,
une plante, un dessin, un ingrédient cru, ni un autre plat). appetissante : netteté, lumière, envie d'en manger.`;
    try {
      const r = await envoyer(`${c.url}/chat/completions`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', ...(c.cle ? { Authorization: `Bearer ${c.cle}` } : {}) },
        body: JSON.stringify({
          model: modele,
          temperature: 0,
          response_format: { type: 'json_object' },
          messages: [{ role: 'user', content: [{ type: 'text', text: question }, { type: 'image_url', image_url: { url } }] }],
        }),
      });
      if (!r.ok) return null;
      const texte = ((await r.json()) as { choices?: Array<{ message?: { content?: string } }> }).choices?.[0]?.message?.content ?? '';
      const avis = SchemaAvis.safeParse(lireJson(texte));
      return avis.success ? avis.data.montreLePlat && avis.data.appetissante >= 5 : null;
    } catch {
      return null;
    }
  };
}

/** La première photo acceptée ; `attente` si le modèle n'a pas pu toutes les regarder. */
export async function premiereBonnePhoto(titre: string, photos: readonly Photo[], juger: JugePhoto): Promise<{ photo: Photo | null; attente: boolean }> {
  let attente = false;
  for (const photo of photos) {
    const avis = await juger(titre, photo.url);
    if (avis) return { photo, attente: false };
    if (avis === null) attente = true;
  }
  return { photo: null, attente };
}
