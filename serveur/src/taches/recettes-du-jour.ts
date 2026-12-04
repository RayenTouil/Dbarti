// Chaque jour : 5 nouvelles recettes du monde, prises au hasard dans le livre de cuisine Wikibooks.
//   npm run recettes:du-jour -- --nombre=5
import { extracteurIA } from '../ia/taches.js';
import { Bibliotheque } from '../recettes/bibliotheque.js';
import { ajouterDepuisWikibooks } from '../recettes/lot.js';
import { telechargerJson } from '../recettes/sources.js';
import { contact, exiger, option, stockage } from './commun.js';
import { iaExigee } from './ia.js';

exiger('GOOGLE_APPLICATION_CREDENTIALS');
const extraire = extracteurIA(iaExigee());
const bib = await Bibliotheque.ouvrir(stockage());
const jour = new Date().toISOString().slice(0, 10);
const compte = await ajouterDepuisWikibooks(bib, extraire, telechargerJson(contact()), { max: option('nombre', 5), graine: jour, journal: console.log });
console.log(`${compte.ajoutee} recette(s) ajoutée(s). ${bib.nombre} recettes dans la base.`);
if (compte.ajoutee === 0) process.exitCode = 1;
