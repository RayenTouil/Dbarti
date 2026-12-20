// Deux recettes sont le même plat si elles ont presque les mêmes ingrédients dans les mêmes
// proportions (« Ojja aux merguez » et « Shakshouka aux merguez »), quel que soit leur titre.
import { normaliser } from '../commun/correspondance.js';
import type { Ingredient, Ligne, Recette } from '../commun/types.js';

type Plat = Pick<Recette, 'titre' | 'lignes'>;
type Ingredients = ReadonlyMap<string, Pick<Ingredient, 'kcalPour100g' | 'grammesParPiece'>>;

/** Poids de chaque ingrédient dans l'énergie du plat (les légumes comptent un peu quand même). */
function profil(lignes: readonly Ligne[], ingredients: Ingredients): Map<string, number> {
  const p = new Map<string, number>();
  for (const l of lignes) {
    const i = ingredients.get(l.ingredient);
    const grammes = l.unite === 'pièce' ? l.quantite * (i?.grammesParPiece ?? 100) : l.unite === 'pot' ? l.quantite * 125 : l.quantite;
    p.set(l.ingredient, (p.get(l.ingredient) ?? 0) + (grammes * Math.max(20, i?.kcalPour100g ?? 20)) / 100);
  }
  const norme = Math.hypot(...p.values()) || 1;
  for (const [k, v] of p) p.set(k, v / norme);
  return p;
}

/** 0 : rien en commun ; 1 : mêmes ingrédients, mêmes proportions. */
export function similitude(a: Plat, b: Plat, ingredients: Ingredients): number {
  const pa = profil(a.lignes, ingredients), pb = profil(b.lignes, ingredients);
  let cosinus = 0, communs = 0;
  for (const [k, v] of pa) {
    const w = pb.get(k);
    if (w === undefined) continue;
    cosinus += v * w;
    communs++;
  }
  // Les proportions ne suffisent pas : un risotto aux pois et un risotto aux champignons se ressemblent trop.
  return Math.min(cosinus, 0.2 + communs / new Set([...pa.keys(), ...pb.keys()]).size);
}

/** Écart entre deux titres (nombre de lettres à changer). */
function distance(a: string, b: string): number {
  let ligne = Array.from({ length: b.length + 1 }, (_, i) => i);
  for (let i = 1; i <= a.length; i++) {
    const suivante = [i];
    for (let j = 1; j <= b.length; j++) {
      suivante[j] = Math.min(ligne[j]! + 1, suivante[j - 1]! + 1, ligne[j - 1]! + (a[i - 1] === b[j - 1] ? 0 : 1));
    }
    ligne = suivante;
  }
  return ligne[b.length]!;
}

/** Même titre à une ou deux lettres près : « Baingan bharta » et « Baingan Bartha ». */
export function memeTitre(a: string, b: string): boolean {
  const ma = normaliser(a).split(' '), mb = normaliser(b).split(' ');
  // Seuls les mots longs peuvent différer : « chili con carne » n'est pas « chili sin carne ».
  return ma.length === mb.length && ma.every((m, i) => m === mb[i] || (Math.min(m.length, mb[i]!.length) >= 5 && distance(m, mb[i]!) <= 2));
}

/** La recette déjà connue qui est le même plat, ou undefined. */
export const doublonDe = <T extends Plat>(r: Plat, connues: Iterable<T>, ingredients: Ingredients): T | undefined => {
  for (const c of connues) if (memeTitre(r.titre, c.titre) || similitude(r, c, ingredients) >= 0.95) return c;
  return undefined;
};
