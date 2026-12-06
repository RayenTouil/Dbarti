// Rôle d'une recette dans un repas : un déjeuner ou un dîner a toujours un vrai plat ;
// une salade, une méchouia ou un pain ne sont jamais servis seuls.
import { normaliser } from './correspondance.js';
import type { TypeRepas } from './types.js';

export const ROLES = ['plat', 'accompagnement', 'entree', 'soupe', 'dessert', 'petitDejeuner'] as const;
export type RoleRecette = (typeof ROLES)[number];

/** Au-delà, une salade ou un accompagnement nourrit comme un plat (« salade niçoise au thon »). */
const KCAL_REPAS = 450;

const DESSERT = /\b(makroud|baklawa|gateau|cake|brownie|cookie|mousse|flan|creme caramel|riz au lait|halwa|kaak|yo yo|zrir|assida|mhalbia|tiramisu|panna cotta|crumble|beignet|bambalouni|churros|sorbet|glace|compote|madeleine|financier|clafoutis|tarte (aux|au|a la) (pomme|fraise|citron|chocolat|poire|abricot))/;
const SOUPE = /^(soupe|chorba|veloute|harira|hlalem|gazpacho|minestrone|bouillon|creme de)\b/;
const ENTREE = /^(salade|slata|mechouia|houmous|hummus|baba|mutabbal|moutabal|tzatziki|raita|taboule|tabbouleh|coleslaw|caviar|zaalouk|ajvar|escalivada|kimchi|guacamole|salsa|bruschetta|fattoush|omek houria|dip)\b/;
const ACCOMPAGNEMENT = /^(riz|pommes? de terre|puree|frites|pain|galette|chapati|naan|brocoli|haricots? verts?|carottes?|legumes|gratin dauphinois|mais|quinoa|semoule|boulgour|epinards?|courgettes? sautee)/;
const PROTEINE = /\b(poulet|poisson|boeuf|agneau|veau|viande|oeufs?|thon|crevettes?|merguez|dinde|saumon|calamars?|moules|sardines?|kefta|lentilles|pois chiches|tofu|haricots? (rouges|noirs|blancs))\b/;

/** Lit `roles.txt` : « Titre exact | rôle », une recette par ligne, # pour un commentaire. */
export function lireExceptionsDeRole(texte: string): Map<string, RoleRecette> {
  const exceptions = new Map<string, RoleRecette>();
  for (const ligne of texte.split('\n').map((l) => l.trim())) {
    if (!ligne || ligne.startsWith('#')) continue;
    const [titre, role] = ligne.split('|').map((x) => x.trim());
    if (!titre || !ROLES.includes(role as RoleRecette)) throw new Error(`rôle inconnu : « ${ligne} »`);
    exceptions.set(normaliser(titre), role as RoleRecette);
  }
  return exceptions;
}

export function roleDe(
  titre: string,
  typesRepas: readonly TypeRepas[],
  kcal: number,
  exceptions: ReadonlyMap<string, RoleRecette> = new Map(),
): RoleRecette {
  const t = normaliser(titre);
  const exception = exceptions.get(t);
  if (exception) return exception;
  if (DESSERT.test(t)) return 'dessert';
  if (SOUPE.test(t)) return 'soupe';
  // Servi seulement le matin (pain perdu, pain aux dattes…) : un petit-déjeuner.
  if (typesRepas.length > 0 && typesRepas.every((x) => x === 'petitDejeuner')) return 'petitDejeuner';
  const leger = kcal < KCAL_REPAS;
  if (ENTREE.test(t) && leger) return 'entree';
  if (ACCOMPAGNEMENT.test(t) && leger && !PROTEINE.test(t)) return 'accompagnement';
  return 'plat';
}
