// Ménage de la base, chaque nuit : les doublons et les fausses recettes sortent de l'application,
// et chaque plat est rangé dans la cuisine de son pays.
import { normaliser } from '../commun/correspondance.js';
import type { Stockage } from '../commun/stockage.js';
import { cuisineDe } from './monde.js';

/** Lit `retirees.txt` : « Titre exact | raison ». */
export function lireRetirees(texte: string): Map<string, string> {
  const retirees = new Map<string, string>();
  for (const ligne of texte.split('\n').map((l) => l.trim())) {
    if (!ligne || ligne.startsWith('#')) continue;
    const [titre, raison] = ligne.split('|').map((x) => x.trim());
    if (!titre || !raison) throw new Error(`recette retirée illisible : « ${ligne} »`);
    retirees.set(normaliser(titre), raison);
  }
  return retirees;
}

/** Renvoie le nombre de recettes modifiées. Un document n'est jamais effacé : « retiree » se défait. */
export async function faireLeMenage(s: Stockage, retirees: ReadonlyMap<string, string>): Promise<number> {
  const ingredients = await s.lire('ingredients');
  const changes: [string, Record<string, unknown>][] = [];
  for (const [id, doc] of await s.lire('recettes')) {
    if (typeof doc.titre !== 'string') continue;
    const maj: Record<string, unknown> = {};
    const aRetirer = retirees.has(normaliser(doc.titre));
    if (aRetirer && doc.statut !== 'retiree') maj.statut = 'retiree';
    if (!aRetirer && doc.statut === 'retiree') {
      // Remise en ligne : « à vérifier » tant qu'un de ses ingrédients l'est.
      const lignes = Array.isArray(doc.lignes) ? (doc.lignes as { ingredient: string }[]) : [];
      maj.statut = lignes.some((l) => ingredients.get(l.ingredient)?.aVerifier !== false) ? 'a_verifier' : 'verifiee';
    }
    const cuisine = cuisineDe(doc.pays as string | undefined, String(doc.cuisine ?? ''));
    if (cuisine && cuisine !== doc.cuisine) maj.cuisine = cuisine;
    if (Object.keys(maj).length > 0) changes.push([id, maj]);
  }
  if (changes.length > 0) await s.ecrire('recettes', changes);
  return changes.length;
}
