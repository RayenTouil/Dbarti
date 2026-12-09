// Ce qu'une recette détaillée doit avoir pour qu'on cuisine sans deviner (mêmes règles que
// mobile/test/etapes_test.dart pour les recettes de l'application).
import type { Recette } from './types.js';

const simple = (t: string) =>
  t.toLowerCase().replace(/œ/g, 'oe').normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/’/g, "'");

/** Le mot qui doit apparaître dans les étapes : « huile-olive » → « olive », « oeufs » → « oeuf ». */
export const motCle = (ingredient: string) => ingredient.split('-').at(-1)!.replace(/s$/, '');

const CUISSON = /\b(cuire|cuisez|mijoter|dorer|revenir|sauter|griller|frire)\b/;
const FEU = /feu (doux|moyen|vif)|four|frissonn|ebullition|bouillante/;

/** Les défauts des étapes d'une recette ; liste vide si elles sont détaillées. */
export function defautsDesEtapes(r: Pick<Recette, 'lignes' | 'etapes'>): string[] {
  const defauts: string[] = [];
  if (r.etapes.length < 4) defauts.push(`${r.etapes.length} étapes (au moins 4)`);
  if (!r.etapes[0]?.instruction.startsWith('Préparation')) defauts.push('la première étape n’est pas la préparation');
  const tout = simple(r.etapes.map((e) => e.instruction).join(' '));
  for (const l of r.lignes) if (!tout.includes(motCle(l.ingredient))) defauts.push(`${l.ingredient} absent des étapes`);
  for (const e of r.etapes) {
    const t = simple(e.instruction);
    if (e.instruction.length < 70) defauts.push(`étape ${e.ordre} trop courte`);
    if (!CUISSON.test(t) || t.includes('hors du feu')) continue;
    if (!FEU.test(t)) defauts.push(`étape ${e.ordre} : quel feu ?`);
    if (!e.dureeMinuteur) defauts.push(`étape ${e.ordre} : sans minuteur`);
  }
  return defauts;
}
