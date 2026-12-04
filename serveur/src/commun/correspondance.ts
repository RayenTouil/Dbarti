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
  'huile-tournesol': ['huile de tournesol', 'huile vegetale', 'huile de table'],
  'beurre-cacahuete': ['beurre de cacahuete', 'beurre d arachide'],
  'pate-pizza': ['pate a pizza'],
  'pain-complet': ['pain complet'],
  'fromage-rape': ['fromage rape', 'emmental rape'],
  'concentre-tomate': ['double concentre de tomate', 'concentre de tomate', 'triple concentre de tomate'],
  'tomate-concassee': ['tomate concassee', 'tomate pelee'],
  'pomme-de-terre': ['pomme de terre'],
  'viande-hachee': ['viande hachee', 'hache de boeuf', 'steak hache'],
  'cuisse-poulet': ['cuisse de poulet', 'pilon de poulet'],
  poulet: ['escalope de poulet', 'blanc de poulet', 'filet de poulet', 'poulet'],
  'farine-mais': ['farine de mais'],
  'lait-coco': ['lait de coco'],
  'sauce-soja': ['sauce soja'],
  'chocolat-noir': ['chocolat noir', 'chocolat patissier'],
  avoine: ['flocons d avoine'],
  datte: ['dattes', 'deglet'],
  oeuf: ['oeufs', 'oeuf'],
  lait: ['lait demi ecreme', 'lait entier', 'lait'],
  yaourt: ['yaourt nature', 'yaourt'],
  'petits-pois': ['petit pois'],
  'haricot-vert': ['haricot vert'],
  'poivron': ['poivron'],
};

/** « tomates fraiches » → « tomate fraiche » : le pluriel ne compte pas. */
const singulier = (t: string) => t.split(' ').map((m) => (m.length > 3 ? m.replace(/(s|x)$/, '') : m)).join(' ');

/** Mots placés avant le nom de l'aliment et qui ne disent rien de lui. */
const PREFIXES = /^((carrefour|bio|mini|maxi|extra|super|petit|petite|gros|grosse|grand|grande|nouveau|nouvelle|frais|fraiche|pack|lot|promo|offre|classic|classique|premium|selection|origine|tunisie|tunisien|tunisienne|local|locale)\s+)+/;

function motsCles(i: Ingredient): string[] {
  const nom = normaliser(i.nom);
  const premier = nom.split(' ')[0] ?? nom;
  return [...(EQUIVALENTS[i.id] ?? []), nom, normaliser(i.id.replace(/-/g, ' ')), premier.length > 3 ? premier : nom].map(singulier);
}

/** Unité de l'ingrédient dans les recettes : le contenu du produit doit être dans la même. */
export type UniteRecette = 'g' | 'ml' | 'pièce' | 'pot';

/** Poids d'un pot (yaourt). */
export const GRAMMES_PAR_POT = 125;

/**
 * Le contenu du produit dans l'unité des recettes, ou null s'il ne s'y convertit pas.
 * L'application compare directement les quantités : 1 kg de tomates (120 g pièce) devient 8 pièces.
 */
export function contenuPourRecette(c: Contenu, u: UniteRecette | undefined, i?: Ingredient): Contenu | null {
  if (!u || c.unite === u) return c;
  if (u === 'g' && c.unite === 'ml') return { quantite: c.quantite, unite: 'g' };
  if (u === 'ml' && c.unite === 'g') return { quantite: c.quantite, unite: 'ml' };
  if (u === 'pot' && c.unite === 'g') return { quantite: Math.max(1, Math.round(c.quantite / GRAMMES_PAR_POT)), unite: 'pièce' };
  if (u === 'pièce' && (c.unite === 'g' || c.unite === 'ml') && i?.grammesParPiece) {
    return { quantite: Math.max(1, Math.round(c.quantite / i.grammesParPiece)), unite: 'pièce' };
  }
  if (u === 'g' && c.unite === 'pièce' && i?.grammesParPiece) return { quantite: c.quantite * i.grammesParPiece, unite: 'g' };
  return null;
}

/** Le nom du produit sans sa marque ni les mots vides du début : « Carrefour Bio Riz 1kg » → « riz 1kg ». */
export function nomUtile(nom: string, marque?: string): string {
  let n = normaliser(nom);
  const m = marque ? normaliser(marque) : '';
  if (m && n.startsWith(`${m} `)) n = n.slice(m.length + 1);
  return singulier(n.replace(PREFIXES, ''));
}

/**
 * L'ingrédient auquel correspond le produit, ou null.
 * Le nom du produit (sans marque, sans pluriel) doit commencer par un mot-clé de l'ingrédient
 * (le plus long gagne) ; le produit doit être alimentaire, non transformé (sauf si l'ingrédient
 * l'est lui-même : « concentré de tomate »), et dans une unité convertible en celle des recettes.
 */
export function trouverIngredient(
  nom: string,
  categories: string[],
  contenu: Contenu | null,
  ingredients: Iterable<Ingredient>,
  unites: ReadonlyMap<string, UniteRecette> = new Map(),
  marque?: string,
): string | null {
  if (!contenu) return null;
  if (categories.some((c) => NON_ALIMENTAIRE.test(normaliser(c)))) return null;
  const n = nomUtile(nom, marque);
  let meilleur: { i: Ingredient; mot: string } | null = null;
  for (const i of ingredients) {
    for (const mot of motsCles(i)) {
      if ((n === mot || n.startsWith(`${mot} `)) && (!meilleur || mot.length > meilleur.mot.length)) meilleur = { i, mot };
    }
  }
  if (!meilleur) return null;
  // Le reste du nom ne doit pas dire « sauce », « chips »… ; le mot-clé lui-même peut le dire.
  if (TRANSFORMES.test(n.slice(meilleur.mot.length))) return null;
  // Le meilleur nom ne s'achète pas dans cette unité : pas de repli sur un nom plus court
  // (« pomme de terre » ne devient pas « pomme »).
  if (!contenuPourRecette(contenu, unites.get(meilleur.i.id), meilleur.i)) return null;
  return meilleur.i.id;
}
