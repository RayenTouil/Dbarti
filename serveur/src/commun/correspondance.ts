// Relie un produit du magasin à un ingrédient des recettes.
// D'abord des règles (mots du nom, mots interdits) ; l'IA peut compléter (voir carrefour/ia.ts).
import type { Contenu } from './conditionnement.js';
import type { Ingredient } from './types.js';

export function normaliser(t: string): string {
  return t
    .replace(/[œŒ]/g, 'oe')
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9 ]+/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

/** Mots qui disent qu'un produit est transformé : « sauce tomate » n'est pas une tomate. */
const TRANSFORMES =
  /\b(sauce|concentr|jus\b|chips|biscuit|gateau|bonbon|chocolat|aromatis|soupe|pret a|ketchup|confiture|sirop|boisson|nectar|glace|creme dessert|pizza|surgel|pane|cordon|nugget|bebe|chat\b|chien)/;

/** Noms de rayon qui ne contiennent pas d'aliments. */
const NON_ALIMENTAIRE = /entretien|hygiene|beaute|maison|animal|bebe|electro|textile|jardin|high tech|services|livraison/;

/** Mots-clés d'un ingrédient : son nom, son identifiant, et quelques équivalents courants. */
const EQUIVALENTS: Record<string, string[]> = {
  tomate: ['tomates rondes', 'tomate'],
  'pois-chiche': ['pois chiche'],
  'huile-olive': ['huile d olive'],
  'beurre-cacahuete': ['beurre de cacahuete', 'beurre d arachide'],
  'pate-pizza': ['pate a pizza'],
  'pain-complet': ['pain complet'],
  'fromage-rape': ['fromage rape', 'emmental rape'],
  avoine: ['flocons d avoine'],
  datte: ['dattes', 'deglet'],
  oeuf: ['oeufs', 'oeuf'],
  lait: ['lait demi ecreme', 'lait entier', 'lait'],
  yaourt: ['yaourt nature', 'yaourt'],
};

function motsCles(i: Ingredient): string[] {
  const nom = normaliser(i.nom);
  const premier = nom.split(' ')[0] ?? nom;
  return [...(EQUIVALENTS[i.id] ?? []), nom, normaliser(i.id.replace(/-/g, ' ')), premier.length > 3 ? premier : nom];
}

/** Unité de l'ingrédient dans les recettes : le contenu du produit doit être dans la même. */
export type UniteRecette = 'g' | 'ml' | 'pièce' | 'pot';

function uniteCompatible(c: Contenu, u: UniteRecette | undefined): boolean {
  if (!u) return true;
  if (u === 'pot') return c.unite === 'g';
  return c.unite === u || (u === 'ml' && c.unite === 'g') || (u === 'g' && c.unite === 'ml');
}

/**
 * L'ingrédient auquel correspond le produit, ou null.
 * Le nom du produit doit commencer par un mot-clé de l'ingrédient (le plus long gagne),
 * le produit doit être alimentaire, non transformé, et dans une unité utilisable.
 */
export function trouverIngredient(
  nom: string,
  categories: string[],
  contenu: Contenu | null,
  ingredients: Iterable<Ingredient>,
  unites: ReadonlyMap<string, UniteRecette> = new Map(),
): string | null {
  const n = normaliser(nom);
  if (!contenu || TRANSFORMES.test(n)) return null;
  if (categories.some((c) => NON_ALIMENTAIRE.test(normaliser(c)))) return null;
  let meilleur: { id: string; longueur: number } | null = null;
  for (const i of ingredients) {
    if (!uniteCompatible(contenu, unites.get(i.id))) continue;
    for (const mot of motsCles(i)) {
      if ((n === mot || n.startsWith(`${mot} `)) && (!meilleur || mot.length > meilleur.longueur)) {
        meilleur = { id: i.id, longueur: mot.length };
      }
    }
  }
  return meilleur?.id ?? null;
}
