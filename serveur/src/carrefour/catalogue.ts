// Enregistre une collecte : tous les produits dans `produits`, et ceux qui servent aux recettes
// dans `catalogues/<enseigne>/produits` (la seule partie lue par l'application).
import { contenuPourRecette, trouverIngredient, type UniteRecette } from '../commun/correspondance.js';
import { lireContenu, texteConditionnement } from '../commun/conditionnement.js';
import type { Doc, Stockage } from '../commun/stockage.js';
import type { Ingredient, Produit, Recette } from '../commun/types.js';

/** Unité la plus utilisée pour chaque ingrédient dans les recettes. */
export function unitesDesRecettes(recettes: Iterable<Recette>): Map<string, UniteRecette> {
  const compte = new Map<string, Map<UniteRecette, number>>();
  for (const r of recettes) {
    for (const l of r.lignes) {
      const c = compte.get(l.ingredient) ?? new Map<UniteRecette, number>();
      c.set(l.unite, (c.get(l.unite) ?? 0) + 1);
      compte.set(l.ingredient, c);
    }
  }
  return new Map([...compte].map(([id, c]) => [id, [...c].sort((a, b) => b[1] - a[1])[0]![0]]));
}

export interface Bilan {
  lus: number;
  relies: number;
  ecrits: number;
  disparus: number;
}

const differe = (a: Doc | undefined, b: Produit) =>
  !a || a.prixDT !== b.prixDT || a.disponible !== b.disponible || a.ingredient !== b.ingredient ||
  a.libelle !== b.libelle || a.photoUrl !== b.photoUrl || a.conditionnement !== b.conditionnement;

/**
 * Relie chaque produit à un ingrédient, puis écrit seulement ce qui a changé.
 * Un produit absent de la collecte devient indisponible. Si la collecte rapporte moins de la
 * moitié des produits connus, le site a sans doute changé : rien n'est écrit.
 */
export async function enregistrerCatalogue(
  stockage: Stockage,
  enseigne: string,
  produits: Produit[],
  ingredients: Iterable<Ingredient>,
  unites: ReadonlyMap<string, UniteRecette>,
  ia?: (sansIngredient: Produit[]) => Promise<Map<string, string>>,
): Promise<Bilan> {
  const liste = [...ingredients];
  for (const p of produits) {
    p.ingredient = trouverIngredient(p.libelle, p.categories, p.conditionnement ? lireContenu(p.conditionnement) : null, liste, unites, p.marque);
    if (p.conditionnement === null) p.ingredient = null;
  }
  if (ia) {
    const proposes = await ia(produits.filter((p) => p.ingredient === null && p.conditionnement !== null && p.disponible));
    for (const p of produits) p.ingredient ??= proposes.get(p.reference) ?? null;
  }

  const tous = `produits_${enseigne}`;
  const catalogue = `catalogues/${enseigne}/produits`;
  const connus = await stockage.lire(tous);
  const vus = new Set(produits.map((p) => p.reference));
  if (connus.size > 100 && vus.size < connus.size / 2) {
    throw new Error(`Collecte incomplète : ${vus.size} produits lus pour ${connus.size} connus. Rien n'est écrit.`);
  }
  const changes = produits.filter((p) => differe(connus.get(p.reference), p));
  const disparus = [...connus].filter(([id, d]) => !vus.has(id) && d.disponible !== false).map(([id]) => id);

  await stockage.ecrire(tous, changes.map((p) => [p.reference, { ...p, enseigne }] as const));
  await stockage.ecrire(tous, disparus.map((id) => [id, { disponible: false }] as const));
  const relies = changes.filter((p) => p.ingredient !== null || connus.get(p.reference)?.ingredient);
  // Dans le catalogue lu par l'application, le contenu est dans l'unité des recettes
  // (1 kg de tomates → « 8 pièces ») ; le conditionnement vendu reste dans `vendu`.
  const parId = new Map(liste.map((i) => [i.id, i]));
  const pourApplication = (p: Produit) => {
    const c = p.ingredient && p.conditionnement ? lireContenu(p.conditionnement) : null;
    const r = c && p.ingredient ? contenuPourRecette(c, unites.get(p.ingredient), parId.get(p.ingredient)) : null;
    const texte = !r ? p.conditionnement
      : p.ingredient && unites.get(p.ingredient) === 'pot' ? `${r.quantite} pot${r.quantite > 1 ? 's' : ''}`
      : texteConditionnement(r);
    const { site: _site, ...publie } = p;
    return { ...publie, id: p.reference, enseigne, vendu: p.conditionnement, conditionnement: texte };
  };
  await stockage.ecrire(catalogue, relies.map((p) => [p.reference, pourApplication(p)] as const));
  await stockage.ecrire(catalogue, disparus.filter((id) => connus.get(id)?.ingredient).map((id) => [id, { disponible: false }] as const));
  await stockage.definir(`catalogues/${enseigne}`, {
    dateMiseAJour: new Date().toISOString(),
    nbProduits: produits.length,
    nbRelies: produits.filter((p) => p.ingredient !== null).length,
    sansConditionnement: produits.filter((p) => !p.conditionnement).length,
    avecPoidsFiche: produits.filter((p) => p.site?.poids).length,
    // Valeurs de « vendu au poids » sur le site (une clé de champ Firestore ne peut pas être vide).
    venduAuPoids: Object.fromEntries(
      [...produits.reduce((m, p) => {
        const cle = (p.site?.venduAuPoids || 'vide').replace(/[.`/\[\]*~]/g, '_').slice(0, 40);
        return m.set(cle, (m.get(cle) ?? 0) + 1);
      }, new Map<string, number>())].slice(0, 20),
    ),
    // Pour améliorer les règles : des noms de produits alimentaires que rien ne relie encore.
    exemplesNonRelies: produits
      .filter((p) => !p.ingredient && p.disponible && /march|cremerie|epicerie/i.test(p.rayon.normalize('NFD').replace(/[̀-ͯ]/g, '')))
      .filter((_, k) => k % 7 === 0)
      .slice(0, 300)
      .map((p) => p.libelle),
  });
  return { lus: produits.length, relies: produits.filter((p) => p.ingredient).length, ecrits: changes.length + disparus.length, disparus: disparus.length };
}
