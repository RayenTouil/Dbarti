// Transforme le texte d'une recette trouvée (Wikibooks, page web) en recette Dbarti.
// Claude lit et traduit ; le code décide : allergènes, régimes, calories et statut.
import { nutrimentsCoherents } from '../commun/nutriments.js';
import { ROLES } from '../commun/role.js';
import * as z from 'zod/v4';

import { cuisineDe } from './monde.js';
import { allergenesDuNom, identifiant, kcalParPortion, regimesCompatibles } from '../commun/regles.js';
import {
  ALLERGENES, CATEGORIES, CUISINES, EQUIPEMENTS, TYPES_REPAS, UNITES,
  type Ingredient, type Ligne, type Recette,
} from '../commun/types.js';

export const SchemaExtrait = z.object({
  estUneRecette: z.boolean().describe('Faux si le texte n’est pas une recette de plat complète et réalisable.'),
  titre: z.string().describe('Titre en français, court et naturel.'),
  cuisine: z.enum(CUISINES),
  pays: z.string().nullable().describe('Pays d’origine du plat, en français (« Tunisie », « Inde »), ou null.'),
  nature: z.enum([...ROLES, 'autre']).describe(
    'Ce que c’est à table. plat : nourrit seul un adulte, avec une vraie source de protéines. accompagnement : légumes ou féculent servis à côté. '
    + 'entree : salade, dip, beignets. autre : sauce, vinaigrette, confiture, boisson, pâte ou crème à garnir.',
  ),
  typesRepas: z.array(z.enum(TYPES_REPAS)),
  tempsPreparationMin: z.number().int(),
  portions: z.number().int(),
  equipements: z.array(z.enum(EQUIPEMENTS)),
  lignes: z.array(
    z.object({
      ingredientConnu: z.string().nullable().describe('Identifiant d’un ingrédient de la liste, ou null.'),
      nouveau: z
        .object({
          nom: z.string().describe('Nom en français, au pluriel si on l’achète ainsi.'),
          rayon: z.string(),
          kcalPour100g: z.number(),
          allergenes: z.array(z.enum(ALLERGENES)),
          categorie: z.enum(CATEGORIES),
          grammesParPiece: z.number().nullable(),
          nutriments: z
            .object({ proteines: z.number(), glucides: z.number(), lipides: z.number(), fibres: z.number() })
            .nullable()
            .describe('Grammes pour 100 g.'),
        })
        .nullable()
        .describe('Rempli seulement si aucun ingrédient de la liste ne convient.'),
      quantite: z.number(),
      unite: z.enum(UNITES),
    }),
  ),
  etapes: z.array(
    z.object({
      instruction: z.string().describe('Étape réécrite en français simple, avec tes propres mots.'),
      dureeMinuteur: z.number().int().nullable(),
    }),
  ),
  nomPourPhoto: z.string().describe('Nom du plat en anglais, pour chercher une photo libre.'),
});
export type Extrait = z.infer<typeof SchemaExtrait>;

/** Demande à Claude d'extraire la recette (injecté : faux dans les tests). */
export type Extracteur = (texte: string, ingredients: Ingredient[]) => Promise<Extrait | null>;

export function consigneExtraction(ingredients: Ingredient[]): string {
  const liste = ingredients.map((i) => `${i.id} : ${i.nom}`).join('\n');
  return `Tu prépares des recettes pour une application de repas en Tunisie, en français.
On te donne le texte d'une recette. Rends-la dans le format demandé :
- Traduis en français et réécris les étapes avec tes propres mots, simplement. Ne copie pas le texte.
- Quantités en g, ml, pièce ou pot (yaourt). Convertis les tasses et cuillères en g ou ml.
- Pour chaque ingrédient, donne l'identifiant de la liste ci-dessous s'il convient (même produit,
  pas seulement proche). Sinon, décris un nouvel ingrédient avec ses allergènes et ses calories.
- Les ingrédients introuvables en Tunisie : remplace-les par un équivalent courant.
- Si ce n'est pas une recette de plat ou de petit-déjeuner, mets estUneRecette à faux.
- Quantités réalistes : un plat donne 300 à 900 kcal par personne. Ajuste le nombre de portions si besoin.
Ingrédients connus :
${liste}`;
}

export interface Resultat {
  recette: Recette;
  nouveaux: Ingredient[];
}

/** Construit la recette : identifiants, nouveaux ingrédients à vérifier, calories et régimes calculés. */
export function construireRecette(
  e: Extrait,
  source: NonNullable<Recette['source']>,
  connus: ReadonlyMap<string, Ingredient>,
  prefixe: string,
  jour = new Date().toISOString().slice(0, 10),
): Resultat | null {
  if (!e.estUneRecette || e.lignes.length === 0 || e.etapes.length === 0 || e.typesRepas.length === 0) return null;
  if (e.nature === 'autre') return null; // sauce, confiture… : pas un repas
  const tous = new Map(connus);
  const nouveaux: Ingredient[] = [];
  const lignes: Ligne[] = [];
  for (const l of e.lignes) {
    let id = l.ingredientConnu && tous.has(l.ingredientConnu) ? l.ingredientConnu : null;
    if (!id && l.nouveau) {
      id = identifiant(l.nouveau.nom);
      if (!tous.has(id)) {
        const i: Ingredient = {
          id,
          nom: l.nouveau.nom,
          rayon: l.nouveau.rayon,
          kcalPour100g: l.nouveau.kcalPour100g,
          // Les mots du nom ajoutent les allergènes que l'IA aurait oubliés.
          allergenes: [...new Set([...l.nouveau.allergenes, ...allergenesDuNom(l.nouveau.nom)])],
          categorie: l.nouveau.categorie,
          ...(l.nouveau.grammesParPiece ? { grammesParPiece: l.nouveau.grammesParPiece } : {}),
          ...(l.nouveau.nutriments && nutrimentsCoherents(l.nouveau.nutriments, l.nouveau.kcalPour100g) ? { nutriments: l.nouveau.nutriments } : {}),
          aVerifier: true,
        };
        tous.set(id, i);
        nouveaux.push(i);
      }
    }
    if (!id || l.quantite <= 0) return null;
    lignes.push({ ingredient: id, quantite: l.quantite, unite: l.unite });
  }
  const portions = Math.min(Math.max(e.portions, 1), 12);
  const kcal = kcalParPortion(lignes, portions, tous);
  if (kcal === null || kcal < 80 || kcal > 1200) return null; // calories impossibles : recette ignorée
  const aVerifier = lignes.some((l) => tous.get(l.ingredient)!.aVerifier);
  return {
    nouveaux,
    recette: {
      id: `${prefixe}-${identifiant(e.titre)}`,
      titre: e.titre,
      photoUrl: '',
      tempsPreparationMin: Math.max(5, e.tempsPreparationMin),
      portions,
      kcalParPortion: kcal,
      regimesCompatibles: regimesCompatibles(lignes, tous),
      cuisine: cuisineDe(e.pays ?? undefined, e.cuisine),
      pays: e.pays ?? '',
      ajouteeLe: jour,
      typesRepas: e.typesRepas,
      lignes,
      etapes: e.etapes.map((x, i) => ({
        ordre: i + 1,
        instruction: x.instruction,
        ...(x.dureeMinuteur ? { dureeMinuteur: x.dureeMinuteur } : {}),
      })),
      equipements: e.equipements.length > 0 ? e.equipements : ['plaque'],
      source,
      statut: aVerifier ? 'a_verifier' : 'verifiee',
      role: e.nature,
      roleLu: e.nature,
    },
  };
}
