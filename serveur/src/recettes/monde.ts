// Recettes du monde écrites par l'équipe (fichiers donnees/monde/*.txt), dans un format court.
//
// ingredients.txt : une ligne par ingrédient
//   id | Nom | rayon | kcal pour 100 g | allergènes | origine | grammes par pièce | nom anglais (pour la photo)
//   origine : vg végétal, vi viande, po poisson, fm fruits de mer, oe œuf, la laitier, mi miel
//   Une ligne qui commence par « ✓ » a été vérifiée par une personne ; sinon l'ingrédient est « à vérifier ».
//
// recettes-*.txt : un bloc par recette, séparé par une ligne vide
//   Titre | cuisine | repas | minutes | portions | appareils | pays | nom anglais (pour la photo)
//   ingrédient quantité unité, ingrédient quantité unité, …      (unités : g, ml, p = pièce, pot)
//   Étape. {minutes du minuteur} | Étape. | …
//   cuisine : IT FR ME OR IN AS MX AM ; repas : pd dj di ; appareils : pl ca po fo mo mx rc fa cm
import { roleDe, type RoleRecette } from '../commun/role.js';
import { allergenesDuNom, identifiant, kcalParPortion, regimesCompatibles } from '../commun/regles.js';
import { ALLERGENES, type Allergene, type Categorie, type Equipement, type Ingredient, type Recette, type TypeRepas, type Unite } from '../commun/types.js';

const CUISINES: Record<string, string> = {
  IT: 'Italienne', FR: 'Française', ME: 'Méditerranéenne', OR: 'Orientale', IN: 'Indienne', AS: 'Asiatique', MX: 'Mexicaine', AM: 'Américaine',
};
const REPAS: Record<string, TypeRepas> = { pd: 'petitDejeuner', dj: 'dejeuner', di: 'diner' };
const APPAREILS: Record<string, Equipement> = {
  pl: 'plaque', ca: 'casserole', po: 'poele', fo: 'four', mo: 'microOndes', mx: 'mixeur', rc: 'robotCuiseur', fa: 'friteuseAAir', cm: 'cocotteMinute',
};
const ORIGINES: Record<string, Categorie> = { vg: 'vegetal', vi: 'viande', po: 'poisson', fm: 'fruitsDeMer', oe: 'oeuf', la: 'laitier', mi: 'miel' };
const UNITES: Record<string, Unite> = { g: 'g', ml: 'ml', p: 'pièce', pot: 'pot' };

/** La cuisine tunisienne a sa propre catégorie ; les autres pays gardent leur grande famille. */
export const cuisineDe = (pays: string | undefined, cuisine: string) => (pays === 'Tunisie' ? 'Tunisienne' : cuisine);

const champs = (ligne: string) => ligne.split('|').map((x) => x.trim());

export function lireIngredients(texte: string): Ingredient[] {
  const l: Ingredient[] = [];
  for (const brute of texte.split('\n')) {
    const ligne = brute.trim();
    if (!ligne || ligne.startsWith('#')) continue;
    const verifie = ligne.startsWith('✓');
    const [id, nom, rayon, kcal, allergenes, origine, piece, nomPhoto] = champs(verifie ? ligne.slice(1) : ligne);
    const declares = (allergenes ?? '').split(',').map((a) => a.trim()).filter(Boolean);
    const inconnus = declares.filter((a) => !(ALLERGENES as readonly string[]).includes(a));
    if (!id || !nom || !rayon || !kcal || !origine || !ORIGINES[origine] || inconnus.length) {
      throw new Error(`Ingrédient illisible : ${ligne}`);
    }
    l.push({
      id, nom, rayon, kcalPour100g: Number(kcal),
      // Les mots du nom ajoutent un allergène oublié.
      allergenes: [...new Set([...(declares as Allergene[]), ...allergenesDuNom(nom)])],
      categorie: ORIGINES[origine],
      ...(piece ? { grammesParPiece: Number(piece) } : {}),
      ...(nomPhoto ? { nomPhoto } : {}),
      // Toujours écrit (vrai ou faux) : cocher « ✓ » puis relancer `npm run semer` lève le blocage.
      aVerifier: !verifie,
    });
  }
  return l;
}

export interface RecetteMonde extends Recette {
  pays: string;
  nomPhoto: string;
}

export function lireRecettes(
  texte: string,
  ingredients: ReadonlyMap<string, Ingredient>,
  roles: ReadonlyMap<string, RoleRecette> = new Map(),
): { recettes: RecetteMonde[]; erreurs: string[] } {
  const recettes: RecetteMonde[] = [];
  const erreurs: string[] = [];
  const sansCommentaires = texte.split('\n').filter((l) => !l.trim().startsWith('#')).join('\n');
  for (const bloc of sansCommentaires.split(/\n\s*\n/).map((b) => b.trim()).filter(Boolean)) {
    try {
      recettes.push(lireRecette(bloc, ingredients, roles));
    } catch (e) {
      erreurs.push(`${bloc.split('\n')[0]} : ${(e as Error).message}`);
    }
  }
  return { recettes, erreurs };
}

function lireRecette(bloc: string, ingredients: ReadonlyMap<string, Ingredient>, roles: ReadonlyMap<string, RoleRecette>): RecetteMonde {
  const [entete, lignesTexte, etapesTexte] = bloc.split('\n').map((l) => l.trim());
  if (!entete || !lignesTexte || !etapesTexte) throw new Error('il faut 3 lignes');
  const [titre, cuisine, repas, minutes, portions, appareils, pays, nomPhoto] = champs(entete);
  if (!titre || !cuisine || !CUISINES[cuisine]) throw new Error(`cuisine inconnue « ${cuisine} »`);
  const lignes = lignesTexte.split(',').map((x) => {
    const m = /^(\S+)\s+(\d+(?:[.,]\d+)?)\s*(g|ml|p|pot)$/.exec(x.trim());
    if (!m) throw new Error(`ingrédient mal écrit « ${x.trim()} »`);
    if (!ingredients.has(m[1]!)) throw new Error(`ingrédient inconnu « ${m[1]} »`);
    return { ingredient: m[1]!, quantite: Number(m[2]!.replace(',', '.')), unite: UNITES[m[3]!]! };
  });
  const etapes = etapesTexte.split('|').map((x, i) => {
    const m = /\{(\d+)\}/.exec(x);
    return { ordre: i + 1, instruction: x.replace(/\{\d+\}/, '').trim(), ...(m ? { dureeMinuteur: Number(m[1]) } : {}) };
  });
  const types = (repas ?? '').split(',').map((r) => REPAS[r.trim()]);
  const equipements = (appareils ?? '').split(',').map((a) => APPAREILS[a.trim()]);
  if (types.some((t) => !t) || equipements.some((e) => !e)) throw new Error('repas ou appareil inconnu');
  const n = Number(portions);
  const kcal = kcalParPortion(lignes, n, ingredients);
  if (kcal === null || kcal < 80 || kcal > 1600) throw new Error(`calories impossibles : ${kcal}`);
  const id = `m-${identifiant(titre)}`;
  return {
    id, titre, photoUrl: '', tempsPreparationMin: Number(minutes), portions: n, kcalParPortion: kcal,
    regimesCompatibles: regimesCompatibles(lignes, ingredients), cuisine: cuisineDe(pays, CUISINES[cuisine]!),
    typesRepas: types as TypeRepas[], lignes, etapes, equipements: equipements as Equipement[],
    source: { nom: 'Équipe Dbarti, recettes du monde', url: `dbarti:monde:${id}` },
    statut: lignes.some((l) => ingredients.get(l.ingredient)!.aVerifier) ? 'a_verifier' : 'verifiee',
    pays: pays ?? '', nomPhoto: nomPhoto ?? titre,
    role: roleDe(titre, types as TypeRepas[], kcal, roles),
  };
}
