// Première mise en ligne : envoie les 22 recettes, les ingrédients et les enseignes de l'application
// dans Firestore. Sans danger si on le relance (les documents sont fusionnés).
//   npm run semer
import { readFileSync } from 'node:fs';

import type { Categorie } from '../commun/types.js';
import { exiger, stockage } from './commun.js';

exiger('GOOGLE_APPLICATION_CREDENTIALS');
const lire = (nom: string) => JSON.parse(readFileSync(new URL(`../../../mobile/assets/donnees/${nom}`, import.meta.url), 'utf8'));

/** Origine des ingrédients de départ (pour calculer les régimes des futures recettes). */
const CATEGORIES: Record<string, Categorie> = {
  thon: 'poisson', dorade: 'poisson', poulet: 'viande', oeuf: 'oeuf',
  yaourt: 'laitier', lait: 'laitier', feta: 'laitier', 'fromage-rape': 'laitier',
};
/** Poids moyen d'une pièce, pour calculer les calories. */
const PIECES: Record<string, number> = {
  oeuf: 55, banane: 120, orange: 150, tortilla: 60, concombre: 300, 'pate-pizza': 250, dorade: 400,
};

const s = stockage();
const ingredients = lire('ingredients.json') as Array<Record<string, unknown> & { id: string }>;
await s.ecrire('ingredients', ingredients.map((i) => [i.id, {
  ...i, allergenes: i.allergenes ?? [], categorie: CATEGORIES[i.id] ?? 'vegetal',
  ...(PIECES[i.id] ? { grammesParPiece: PIECES[i.id] } : {}),
}] as const));

const savoir = lire('agent_ia.json');
const recettes = lire('recettes.json') as Array<Record<string, unknown> & { id: string }>;
await s.ecrire('recettes', recettes.map((r) => [r.id, {
  ...r,
  typesRepas: savoir.typesDeRepas[r.id] ?? ['dejeuner', 'diner'],
  ...(savoir.methodes[r.id] ? { methodes: savoir.methodes[r.id] } : {}),
  ...(savoir.ingredientsLocaux[r.id] ? { ingredientLocal: savoir.ingredientsLocaux[r.id] } : {}),
  source: { nom: 'Équipe Dbarti', url: `dbarti:${r.id}` },
  statut: 'verifiee',
}] as const));

const enseignes = lire('enseignes.json') as Array<Record<string, unknown> & { id: string }>;
await s.ecrire('enseignes', enseignes.map((e) => [e.id, e] as const));
console.log(`Envoyé : ${ingredients.length} ingrédients, ${recettes.length} recettes, ${enseignes.length} enseignes.`);
