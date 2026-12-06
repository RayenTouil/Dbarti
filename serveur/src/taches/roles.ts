// npm run roles : écrit le rôle de chaque recette de la base (tâche de chaque nuit).
import { readFileSync } from 'node:fs';

import { lireExceptionsDeRole } from '../commun/role.js';
import { mettreAJourLesRoles } from '../recettes/roles.js';
import { stockage } from './commun.js';

const exceptions = lireExceptionsDeRole(readFileSync(new URL('../../donnees/monde/roles.txt', import.meta.url), 'utf8'));
const n = await mettreAJourLesRoles(stockage(), exceptions);
console.log(`Rôles : ${n} recette(s) mise(s) à jour.`);
