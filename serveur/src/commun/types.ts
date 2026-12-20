// Formes des documents Firestore, les mêmes que les modèles Dart de l'application.

export const ALLERGENES = [
  'arachides', 'gluten', 'lactose', 'fruitsDeMer', 'poisson', 'oeufs', 'fruitsACoque', 'soja', 'sesame',
] as const;
export type Allergene = (typeof ALLERGENES)[number];

/** Origine d'un ingrédient : sert à calculer les régimes compatibles. */
export const CATEGORIES = ['viande', 'poisson', 'fruitsDeMer', 'oeuf', 'laitier', 'miel', 'vegetal'] as const;
export type Categorie = (typeof CATEGORIES)[number];

export const CUISINES = [
  'Tunisienne', 'Italienne', 'Indienne', 'Mexicaine', 'Méditerranéenne', 'Asiatique', 'Orientale', 'Américaine', 'Française',
] as const;

export const EQUIPEMENTS = [
  'plaque', 'casserole', 'poele', 'four', 'microOndes', 'mixeur', 'robotCuiseur', 'friteuseAAir', 'cocotteMinute',
] as const;
export type Equipement = (typeof EQUIPEMENTS)[number];

export const TYPES_REPAS = ['petitDejeuner', 'dejeuner', 'diner'] as const;
export type TypeRepas = (typeof TYPES_REPAS)[number];

export const UNITES = ['g', 'ml', 'pièce', 'pot'] as const;
export type Unite = (typeof UNITES)[number];

export type Regime = 'vegetarien' | 'vegane' | 'sansGluten';

/** Pour 100 g d'ingrédient, en grammes. */
export interface Nutriments {
  proteines: number;
  glucides: number;
  lipides: number;
  fibres: number;
}

export interface Ingredient {
  id: string;
  nom: string;
  rayon: string;
  kcalPour100g: number;
  nutriments?: Nutriments;
  allergenes?: Allergene[];
  categorie?: Categorie;
  /** Poids moyen d'une pièce, pour calculer les calories (œuf : 55 g). */
  grammesParPiece?: number;
  /** Ajouté par la collecte : ses allergènes attendent la vérification d'une personne. */
  aVerifier?: boolean;
  estLocal?: boolean;
  /** Nom anglais, pour chercher une photo libre. */
  nomPhoto?: string;
  photoUrl?: string;
  photo?: { auteur?: string; licence: string; page: string };
}

export interface Ligne {
  ingredient: string;
  quantite: number;
  unite: Unite;
}

export interface Etape {
  ordre: number;
  instruction: string;
  dureeMinuteur?: number;
}

/** Méthode de remplacement quand un appareil manque (« Sans mixeur »). */
export interface Methode {
  description: string;
  ordreEtape?: number;
  instruction?: string;
  conseil?: string;
}

export interface Recette {
  id: string;
  titre: string;
  photoUrl: string;
  tempsPreparationMin: number;
  portions: number;
  kcalParPortion: number;
  regimesCompatibles: Regime[];
  cuisine: string;
  /** Pays d'origine du plat : le planning sert surtout la cuisine du pays de l'utilisateur. */
  pays?: string;
  /** Jour d'arrivée d'une recette collectée (AAAA-MM-JJ), pour le filtre « Nouvelles ». */
  ajouteeLe?: string;
  typesRepas: TypeRepas[];
  lignes: Ligne[];
  etapes: Etape[];
  equipements: Equipement[];
  methodes?: Partial<Record<Equipement, Methode>>;
  ingredientLocal?: string;
  source?: { nom: string; url: string; licence?: string };
  photo?: { auteur?: string; licence: string; page: string };
  statut: 'verifiee' | 'a_verifier' | 'retiree';
  /** Place dans un repas : un déjeuner ou un dîner a toujours un `plat`. */
  role?: import('./role.js').RoleRecette;
  /** Rôle lu par l'IA dans la recette d'origine ; les exceptions de l'équipe passent avant. */
  roleLu?: import('./role.js').RoleRecette;
}

/** Produit d'une enseigne, tel que collecté. */
export interface Produit {
  reference: string;
  libelle: string;
  /** « 500 g », « 1 kg », « 1 L », « 6 pièces » ; null si illisible. */
  conditionnement: string | null;
  prixDT: number;
  rayon: string;
  categories: string[];
  photoUrl?: string;
  marque?: string;
  disponible: boolean;
  /** Ingrédient des recettes auquel le produit correspond, ou null. */
  ingredient: string | null;
  /** Valeurs brutes du site (vendu au poids, poids de la fiche), pour vérifier les règles. */
  site?: { venduAuPoids: string; poids: number | null };
}

/** Le profil enregistré par l'application (utilisateurs/{uid}.profil). */
export interface Profil {
  objectif: string;
  regime: 'aucun' | Regime;
  allergies: Allergene[];
  exclus: string[];
  cuisinesPreferees: string[];
  tempsMaxMinutes: number;
  nbPersonnes: number;
  budgetHebdoDT: number | null;
  equipements: Equipement[];
  besoinKcal: number;
}
