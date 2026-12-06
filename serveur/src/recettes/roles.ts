// Écrit le rôle de chaque recette de la base (plat, accompagnement, entrée…), y compris
// pour les recettes collectées avant que le rôle existe.
import { roleDe, type RoleRecette } from '../commun/role.js';
import type { Stockage } from '../commun/stockage.js';
import type { TypeRepas } from '../commun/types.js';

/** Renvoie le nombre de recettes dont le rôle a changé. */
export async function mettreAJourLesRoles(s: Stockage, exceptions: ReadonlyMap<string, RoleRecette>): Promise<number> {
  const changes: [string, { role: RoleRecette }][] = [];
  for (const [id, doc] of await s.lire('recettes')) {
    if (typeof doc.titre !== 'string') continue;
    const types = Array.isArray(doc.typesRepas) ? (doc.typesRepas as TypeRepas[]) : [];
    const role = roleDe(doc.titre, types, Number(doc.kcalParPortion) || 0, exceptions);
    if (doc.role !== role) changes.push([id, { role }]);
  }
  if (changes.length > 0) await s.ecrire('recettes', changes);
  return changes.length;
}
