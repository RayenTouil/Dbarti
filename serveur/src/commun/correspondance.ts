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

/** Un autre produit qui porte le même mot : « eau de géranium » n'est pas de l'eau à boire. */
const INTRUS = /\b(energisant|energetique|energy|geranium|fleur|parfum|a boire|vapeur)/;

/** Premiers mots trop larges pour reconnaître un aliment seuls : « boisson » n'est pas « boisson au soja ». */
const GENERIQUES = new Set([
  'boisson', 'sauce', 'fromage', 'pate', 'creme', 'huile', 'farine', 'pain', 'graine', 'graines', 'poudre', 'feuille',
  'feuilles', 'filet', 'filets', 'vinaigre', 'noix', 'lait', 'beurre', 'haricot', 'haricots', 'fruit', 'fruits', 'steak',
  'viande', 'sucre', 'melange', 'bouillon', 'sirop', 'extrait', 'flocons', 'fecule', 'galette', 'galettes', 'cuisse', 'cuisses',
]);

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
  dorade: ['dorade', 'daurade'],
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
  const seul = premier.length > 3 && !GENERIQUES.has(premier) ? premier : nom;
  return [...(EQUIVALENTS[i.id] ?? []), nom, normaliser(i.id.replace(/-/g, ' ')), seul].map(singulier);
}

const MOTS_VIDES = new Set(['de', 'du', 'des', 'la', 'le', 'les', 'au', 'aux', 'en', 'et', 'l', 'd', 'a']);

/**
 * L'IA propose un lien, le code le vérifie : tous les mots d'un nom de l'ingrédient doivent être dans
 * celui du produit, et le produit ne doit pas être transformé (sauf si l'ingrédient l'est lui-même).
 */
export function lienPlausible(nom: string, ingredient: Ingredient, marque?: string): boolean {
  const n = nomUtile(nom, marque);
  const mots = new Set(n.split(' '));
  return motsCles(ingredient).some((cle) => {
    const attendus = cle.split(' ').filter((m) => !MOTS_VIDES.has(m));
    if (!attendus.length || !attendus.every((m) => mots.has(m))) return false;
    const reste = n.split(' ').filter((m) => !attendus.includes(m)).join(' ');
    return !TRANSFORMES.test(reste) && !INTRUS.test(reste);
  });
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
  const reste = n.slice(meilleur.mot.length);
  if (TRANSFORMES.test(reste) || INTRUS.test(reste)) return null;
  // Le meilleur nom ne s'achète pas dans cette unité : pas de repli sur un nom plus court
  // (« pomme de terre » ne devient pas « pomme »).
  if (!contenuPourRecette(contenu, unites.get(meilleur.i.id), meilleur.i)) return null;
  return meilleur.i.id;
}
