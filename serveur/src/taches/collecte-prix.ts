// Collecte des prix carrefour.tn → Firestore. Lancée chaque nuit, ou à la main : `npm run prix`.
import { enregistrerCatalogue, unitesDesRecettes } from '../carrefour/catalogue.js';
import { collecterCarrefour, requeteCarrefour } from '../carrefour/collecte.js';
import type { Ingredient } from '../commun/types.js';
import { configIA, demandeur } from '../ia/modele.js';
import { relierParIA } from '../ia/taches.js';
import { contact, exiger, recettes, stockage } from './commun.js';

exiger('GOOGLE_APPLICATION_CREDENTIALS');
const s = stockage();
const ingredients = [...(await s.lire('ingredients')).values()] as unknown as Ingredient[];
const produits = await collecterCarrefour(requeteCarrefour(contact()), { journal: console.log });
// Avec une IA gratuite configurée, les produits que les règles ne reconnaissent pas lui sont proposés.
const c = configIA();
const ia = c ? relierParIA(demandeur(c), ingredients) : undefined;
const bilan = await enregistrerCatalogue(s, 'carrefour', produits, ingredients, unitesDesRecettes(await recettes(s)), ia);
console.log(`Carrefour : ${bilan.lus} produits lus, ${bilan.relies} reliés à un ingrédient, ${bilan.ecrits} écritures, ${bilan.disparus} disparus.`);
