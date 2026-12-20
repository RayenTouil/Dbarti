// Protéines, glucides, lipides et fibres des ingrédients : c'est ce qui permet au planning de
// suivre un objectif (prendre du muscle, perdre du poids) et pas seulement des calories.
import type { Nutriments } from './types.js';

/** Lit `nutriments.txt` : « id, id | protéines | glucides | lipides | fibres » pour 100 g. */
export function lireNutriments(texte: string): Map<string, Nutriments> {
  const table = new Map<string, Nutriments>();
  for (const ligne of texte.split('\n').map((l) => l.trim())) {
    if (!ligne || ligne.startsWith('#')) continue;
    const [ids, ...valeurs] = ligne.split('|').map((x) => x.trim());
    const [proteines, glucides, lipides, fibres] = valeurs.map(Number);
    if (!ids || valeurs.length !== 4 || valeurs.some((v) => v === '' || !(Number(v) >= 0))) {
      throw new Error(`nutriments illisibles : « ${ligne} »`);
    }
    for (const id of ids.split(',').map((x) => x.trim())) {
      if (table.has(id)) throw new Error(`nutriments en double : ${id}`);
      table.set(id, { proteines: proteines!, glucides: glucides!, lipides: lipides!, fibres: fibres! });
    }
  }
  return table;
}

/** Calories retrouvées depuis les nutriments (4 kcal/g, 9 pour les lipides, 2 pour les fibres). */
export const kcalDesNutriments = (n: Nutriments) => 4 * n.proteines + 4 * n.glucides + 9 * n.lipides + 2 * n.fibres;

/** Vrai si les nutriments vont avec les calories connues : une valeur inventée par l'IA est refusée. */
export function nutrimentsCoherents(n: Nutriments, kcalPour100g: number): boolean {
  if (Object.values(n).some((v) => !Number.isFinite(v) || v < 0 || v > 100)) return false;
  if (n.proteines + n.glucides + n.lipides + n.fibres > 105) return false;
  return Math.abs(kcalDesNutriments(n) - kcalPour100g) <= Math.max(25, kcalPour100g * 0.25);
}
