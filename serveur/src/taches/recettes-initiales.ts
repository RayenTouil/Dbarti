// Remplit la base avec le livre de cuisine Wikibooks (environ 3 800 pages, licence CC BY-SA 4.0).
// Reprend là où elle s'est arrêtée : une page déjà lue n'est pas relue.
//   npm run recettes:initiales -- --max=300
import { extracteurIA } from '../ia/taches.js';
import { Bibliotheque } from '../recettes/bibliotheque.js';
import { ajouterDepuisWikibooks } from '../recettes/lot.js';
import { telechargerJson } from '../recettes/sources.js';
import { contact, exiger, option, stockage } from './commun.js';
import { iaExigee } from './ia.js';

exiger('GOOGLE_APPLICATION_CREDENTIALS');
const extraire = extracteurIA(iaExigee());
const bib = await Bibliotheque.ouvrir(stockage());
const compte = await ajouterDepuisWikibooks(bib, extraire, telechargerJson(contact()), { max: option('max', 300), journal: console.log });
console.log(`Terminé : ${JSON.stringify(compte)}. ${bib.nombre} recettes dans la base.`);
