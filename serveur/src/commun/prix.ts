// Prix de référence des ingrédients (donnees/monde/prix.txt) : ce que coûte un ingrédient que le
// catalogue Carrefour ne relie pas. Chaque prix est converti dans les unités des recettes.
import type { Ingredient, Unite } from './types.js';

/** Dinars pour une unité de recette : 1 g, 1 ml, 1 pièce, 1 pot. */
export type PrixParUnite = Partial<Record<Unite, number>>;

export interface PrixReference {
  parUnite: PrixParUnite;
  source: string;
}

const GRAMMES_PAR_POT = 125;
const net = (x: number) => Math.round(x * 1e6) / 1e6;

/** Lit « id | prix | kg, l ou pièce | source » ; une ligne qui commence par « # » est un commentaire. */
export function lirePrix(texte: string, ingredients: ReadonlyMap<string, Ingredient>): Map<string, PrixReference> {
  const prix = new Map<string, PrixReference>();
  for (const brute of texte.split('\n')) {
    const ligne = brute.trim();
    if (!ligne || ligne.startsWith('#')) continue;
    const [id = '', montant = '', par = '', source = ''] = ligne.split('|').map((x) => x.trim());
    const dt = Number(montant);
    if (!id || !source || !(dt > 0) || !['kg', 'l', 'pièce'].includes(par)) throw new Error(`Prix illisible : ${ligne}`);
    const i = ingredients.get(id);
    if (!i) throw new Error(`Prix d'un ingrédient inconnu : ${id}`);
    if (prix.has(id)) throw new Error(`Prix donné deux fois : ${id}`);
    const gramme = par === 'pièce' ? (i.grammesParPiece ? dt / i.grammesParPiece : undefined) : dt / 1000;
    const piece = par === 'pièce' ? dt : i.grammesParPiece ? (dt * i.grammesParPiece) / 1000 : undefined;
    const parUnite: PrixParUnite = {};
    if (gramme !== undefined) Object.assign(parUnite, { g: net(gramme), ml: net(gramme), pot: net(gramme * GRAMMES_PAR_POT) });
    if (piece !== undefined) parUnite['pièce'] = net(piece);
    prix.set(id, { parUnite, source });
  }
  return prix;
}
