// Mise en route, et après chaque modification des fichiers de l'équipe : envoie dans Firestore
// les ingrédients (donnees/monde/ingredients.txt), les 22 recettes de l'application, les recettes
// du monde (donnees/monde/recettes-*.txt) et les enseignes. Sans danger si on le relance.
//   npm run semer
import { readdirSync, readFileSync } from 'node:fs';

import { lirePrix } from '../commun/prix.js';
import { lireExceptionsDeRole, roleDe } from '../commun/role.js';
import { lireIngredients, lireRecettes } from '../recettes/monde.js';
import { exiger, stockage } from './commun.js';

exiger('GOOGLE_APPLICATION_CREDENTIALS');
const monde = new URL('../../donnees/monde/', import.meta.url);
const app = new URL('../../../mobile/assets/donnees/', import.meta.url);
const json = (nom: string) => JSON.parse(readFileSync(new URL(nom, app), 'utf8'));

const ingredients = lireIngredients(readFileSync(new URL('ingredients.txt', monde), 'utf8'));
const parId = new Map(ingredients.map((i) => [i.id, i]));
// Le prix de référence sert quand le catalogue Carrefour ne relie pas l'ingrédient.
const prix = lirePrix(readFileSync(new URL('prix.txt', monde), 'utf8'), parId);
const roles = lireExceptionsDeRole(readFileSync(new URL('roles.txt', monde), 'utf8'));
const recettes = readdirSync(monde).filter((f) => f.startsWith('recettes-')).flatMap((f) => {
  const { recettes, erreurs } = lireRecettes(readFileSync(new URL(f, monde), 'utf8'), parId, roles);
  if (erreurs.length) throw new Error(`${f} :\n${erreurs.join('\n')}`);
  return recettes;
});

const s = stockage();
await s.ecrire('ingredients', ingredients.map((i) => [i.id, {
  ...i,
  ...(prix.has(i.id) ? { prixParUnite: prix.get(i.id)!.parUnite, prixSource: prix.get(i.id)!.source } : {}),
}] as const));

// Les 22 recettes de l'application, avec ce que l'agent local sait d'elles.
const savoir = json('agent_ia.json');
const depart = json('recettes.json') as Array<Record<string, unknown> & { id: string }>;
await s.ecrire('recettes', depart.map((r) => [r.id, {
  ...r,
  typesRepas: savoir.typesDeRepas[r.id] ?? ['dejeuner', 'diner'],
  role: roleDe(String(r.titre), savoir.typesDeRepas[r.id] ?? ['dejeuner', 'diner'], Number(r.kcalParPortion), roles),
  ...(savoir.methodes[r.id] ? { methodes: savoir.methodes[r.id] } : {}),
  ...(savoir.ingredientsLocaux[r.id] ? { ingredientLocal: savoir.ingredientsLocaux[r.id] } : {}),
  source: { nom: 'Équipe Dbarti', url: `dbarti:${r.id}` },
  statut: 'verifiee',
}] as const));

// Les recettes du monde. La photo, cherchée ensuite par `npm run photos`, n'est pas effacée.
await s.ecrire('recettes', recettes.map((r) => {
  const { photoUrl: _photo, ...sansPhoto } = r;
  return [r.id, sansPhoto] as const;
}));

const enseignes = json('enseignes.json') as Array<Record<string, unknown> & { id: string }>;
await s.ecrire('enseignes', enseignes.map((e) => [e.id, e] as const));
const aVerifier = ingredients.filter((i) => i.aVerifier).length;
console.log(`Envoyé : ${ingredients.length} ingrédients (${aVerifier} à vérifier), ${depart.length + recettes.length} recettes, ${enseignes.length} enseignes.`);
