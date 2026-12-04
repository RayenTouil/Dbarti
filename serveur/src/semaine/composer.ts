// La semaine : le code garde seulement les recettes sûres pour le profil enregistré,
// Claude en choisit 21, le code vérifie chaque choix et complète ce qui manque.
import * as z from 'zod/v4';

import { raisonDuRefus, type Ingredients } from '../commun/regles.js';
import { TYPES_REPAS, type Profil, type Recette, type TypeRepas } from '../commun/types.js';

export const SchemaSemaine = z.object({
  jours: z.array(z.object({ petitDejeuner: z.string(), dejeuner: z.string(), diner: z.string() })),
});
export type ChoixIA = z.infer<typeof SchemaSemaine>;

/** Demande à Claude (injecté : faux dans les tests). Renvoie null si l'IA ne répond pas. */
export type Choisisseur = (consigne: string) => Promise<ChoixIA | null>;

export interface RepasChoisi {
  jour: number;
  type: TypeRepas;
  recette: string;
}

export class ErreurSemaine extends Error {}

const NOMS: Record<TypeRepas, string> = { petitDejeuner: 'petit-déjeuner', dejeuner: 'déjeuner', diner: 'dîner' };

/** Le profil envoyé à Claude : aucun nom, aucune adresse, aucune allergie (déjà filtrées par le code). */
export function consigneSemaine(p: Profil, sures: Recette[], variante: number): string {
  const lignes = sures.map((r) => `${r.id} | ${r.titre} | ${r.typesRepas.join(',')} | ${r.kcalParPortion} kcal | ${r.tempsPreparationMin} min | ${r.cuisine}`);
  return `Compose les repas d'une semaine (7 jours, du lundi au dimanche) pour une famille.
- Cible : environ ${p.besoinKcal} kcal par jour et par personne, objectif « ${p.objectif} ».
- Cuisines aimées : ${p.cuisinesPreferees.join(', ') || 'toutes'}. Temps conseillé : ${p.tempsMaxMinutes} min par repas.
- Budget de la semaine : ${p.budgetHebdoDT ?? '?'} DT pour ${p.nbPersonnes} personne(s) : préfère les plats simples si le budget est petit.
- Varie les plats : pas deux fois le même plat le même jour, et pas plus de deux fois par semaine.
- Version ${variante + 1} : propose une semaine différente des précédentes.
Utilise seulement les identifiants ci-dessous, et seulement pour le repas indiqué (3e colonne).
${lignes.join('\n')}`;
}

/** Recettes sûres, par repas. Lève ErreurSemaine si un repas n'a aucune recette possible. */
export function recettesSures(p: Profil, recettes: Recette[], ingredients: Ingredients): Map<TypeRepas, Recette[]> {
  const sures = recettes.filter((r) => raisonDuRefus(r, p, ingredients) === null);
  const parType = new Map<TypeRepas, Recette[]>();
  for (const t of TYPES_REPAS) {
    const l = sures.filter((r) => r.typesRepas.includes(t)).sort((a, b) => a.id.localeCompare(b.id));
    if (l.length === 0) {
      throw new ErreurSemaine(`Aucune recette compatible pour le ${NOMS[t]}. Assouplissez vos contraintes dans le profil.`);
    }
    parType.set(t, l);
  }
  return parType;
}

export async function composerSemaine(
  p: Profil,
  recettes: Recette[],
  ingredients: Ingredients,
  choisir: Choisisseur,
  variante = 0,
): Promise<{ repas: RepasChoisi[]; ia: boolean }> {
  const parType = recettesSures(p, recettes, ingredients);
  const toutes = [...new Map([...parType.values()].flat().map((r) => [r.id, r])).values()];
  const choix = await choisir(consigneSemaine(p, toutes, variante)).catch(() => null);
  const repas: RepasChoisi[] = [];
  let parIA = 0;
  for (let jour = 0; jour < 7; jour++) {
    const duJour = new Set<string>();
    for (const [n, type] of TYPES_REPAS.entries()) {
      const possibles = parType.get(type)!;
      const propose = choix?.jours[jour]?.[type];
      let id = propose && possibles.some((r) => r.id === propose) && !duJour.has(propose) ? propose : undefined;
      if (id) parIA++;
      // Sinon : un plat sûr choisi par le code, différent des autres plats du jour.
      for (let k = 0; !id && k < possibles.length; k++) {
        const r = possibles[(jour * 3 + n + variante * 7 + k) % possibles.length]!;
        if (!duJour.has(r.id) || k === possibles.length - 1) id = r.id;
      }
      duJour.add(id!);
      repas.push({ jour, type, recette: id! });
    }
  }
  return { repas, ia: parIA >= 15 };
}
