// Choix des photos libres : d'abord le plat lui-même, sinon son ingrédient principal.
import { normaliser } from '../commun/correspondance.js';
import type { Ingredient, Ligne } from '../commun/types.js';

export interface Photo {
  url: string;
  auteur: string;
  licence: string;
  page: string;
}

/** Les recherches à essayer, de la plus précise à la plus large : « chicken tinga », puis « tinga ». */
export function recherches(nom: string): string[] {
  const mots = nom.trim().split(/\s+/).filter(Boolean);
  const essais = [mots.join(' ')];
  if (mots.length > 2) essais.push(mots.slice(0, 2).join(' '));
  if (mots.length > 1) essais.push(mots.slice(-1)[0]!);
  return [...new Set(essais)].filter((e) => e.length > 2);
}

/** Épices, huiles, sel, farine… : montrés en dernier recours seulement. */
const DISCRETS = /^(sel|poivre|sucre|huile-|vinaigre|levure|cumin|paprika|curcuma|cannelle|carvi|ras-el|garam|curry|piment-poudre|origan|thym|laurier|safran|vanille|bouillon|sauce-|ail$|maizena|farine)/;

/** L'ingrédient le plus présent du plat (en grammes) qui a une photo. */
export function photoDeSecours(
  lignes: readonly Ligne[],
  ingredients: ReadonlyMap<string, Ingredient & { photoUrl?: string; photo?: Omit<Photo, 'url'> }>,
): (Photo & { ingredient: string }) | null {
  const poids = (l: Ligne) => {
    const i = ingredients.get(l.ingredient);
    return l.unite === 'pièce' ? l.quantite * (i?.grammesParPiece ?? 100) : l.unite === 'pot' ? l.quantite * 125 : l.quantite;
  };
  const tries = [...lignes].sort((a, b) => poids(b) - poids(a));
  // Les épices et la farine seulement si le plat n'a rien d'autre (beignets : farine).
  const ordre = [...tries.filter((l) => !DISCRETS.test(l.ingredient)), ...tries.filter((l) => DISCRETS.test(l.ingredient))];
  for (const l of ordre) {
    const i = ingredients.get(l.ingredient);
    if (i?.photoUrl && i.photo) return { url: i.photoUrl, ...i.photo, auteur: i.photo.auteur ?? 'auteur inconnu', ingredient: i.id };
  }
  return null;
}

/** « ingrédient » : la photo de l'ingrédient principal ; sinon un fichier de Wikimedia Commons (« File:… »). */
export type PhotoChoisie = 'ingrédient' | `File:${string}`;

/** Lit `donnees/monde/photos.txt` : « Titre exact | File:Nom.jpg » ou « Titre exact | ingrédient ». */
export function lirePhotosChoisies(texte: string): Map<string, PhotoChoisie> {
  const choix = new Map<string, PhotoChoisie>();
  for (const ligne of texte.split('\n').map((l) => l.trim())) {
    if (!ligne || ligne.startsWith('#')) continue;
    const [titre, valeur] = ligne.split('|').map((x) => x.trim());
    if (!titre || !valeur || !(valeur === 'ingrédient' || valeur.startsWith('File:'))) {
      throw new Error(`photo choisie illisible : « ${ligne} »`);
    }
    choix.set(normaliser(titre), valeur as PhotoChoisie);
  }
  return choix;
}
