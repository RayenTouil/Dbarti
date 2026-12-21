// Ce que l'IA fait pour le serveur : lire une recette, relier des produits aux ingrédients.
import { lienPlausible } from '../commun/correspondance.js';
import * as z from 'zod/v4';

import type { Ingredient, Produit } from '../commun/types.js';
import { consigneExtraction, SchemaExtrait, type Extracteur } from '../recettes/extraction.js';
import type { DemandeJson } from './modele.js';

export function extracteurIA(demander: DemandeJson): Extracteur {
  return (texte, ingredients) => demander(consigneExtraction(ingredients), `<recette>\n${texte.slice(0, 20000)}\n</recette>`, SchemaExtrait);
}

const SchemaLiens = z.object({
  liens: z.array(z.object({ reference: z.string(), ingredient: z.string().nullable() })),
});

/** Relie par lots les produits que les règles n'ont pas reconnus. Un identifiant inconnu est ignoré. */
export function relierParIA(demander: DemandeJson, ingredients: Ingredient[], taille = 60) {
  const parId = new Map(ingredients.map((i) => [i.id, i]));
  const systeme = `Pour chaque produit de supermarché, donne l'identifiant de l'ingrédient de cuisine qu'il est,
ou null s'il n'en est pas un (produit transformé, mélange, dessert, boisson, ou ingrédient absent de la liste).
Ingrédients :\n${ingredients.map((i) => `${i.id} : ${i.nom}`).join('\n')}`;
  return async (produits: Produit[]): Promise<Map<string, string>> => {
    const liens = new Map<string, string>();
    for (let i = 0; i < produits.length; i += taille) {
      const lot = produits.slice(i, i + taille);
      const r = await demander(systeme, lot.map((p) => `${p.reference} | ${p.libelle} | ${p.rayon}`).join('\n'), SchemaLiens).catch(() => null);
      for (const l of r?.liens ?? []) {
        const produit = lot.find((p) => p.reference === l.reference);
        const ingredient = l.ingredient ? parId.get(l.ingredient) : undefined;
        if (produit && ingredient && lienPlausible(produit.libelle, ingredient, produit.marque)) liens.set(produit.reference, ingredient.id);
      }
    }
    return liens;
  };
}
