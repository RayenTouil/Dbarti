// Remplit la base avec le livre de cuisine Wikibooks (environ 3 800 pages, licence CC BY-SA 4.0).
// Reprend là où elle s'est arrêtée : une page déjà lue n'est pas relue.
//   npm run recettes:initiales -- --max=300
import { extracteurClaude } from '../recettes/claude.js';
import { Bibliotheque } from '../recettes/bibliotheque.js';
import { pagesWikibooks, telechargerJson, texteWikibooks, urlWikibooks } from '../recettes/sources.js';
import { contact, exiger, option, stockage } from './commun.js';

exiger('GOOGLE_APPLICATION_CREDENTIALS');
exiger('ANTHROPIC_API_KEY');
const max = option('max', 300);
const t = telechargerJson(contact());
const bib = await Bibliotheque.ouvrir(stockage());
const extraire = extracteurClaude();
const compte = { ajoutee: 0, 'deja-connue': 0, 'pas-une-recette': 0, erreur: 0 };

for (const titre of await pagesWikibooks(t)) {
  if (compte.ajoutee >= max) break;
  const url = urlWikibooks(titre);
  if (bib.dejaLue(url)) continue;
  try {
    const texte = await texteWikibooks(t, titre);
    if (texte.length < 200) continue;
    const issue = await bib.ajouter(texte, { nom: 'Wikibooks Cookbook', url, licence: 'CC BY-SA 4.0' }, 'w', extraire, t);
    compte[issue]++;
    console.log(`${issue.padEnd(16)} ${titre}`);
  } catch (e) {
    compte.erreur++;
    console.error(`erreur           ${titre} : ${(e as Error).message}`);
  }
  await new Promise((r) => setTimeout(r, 500));
}
console.log(`Terminé : ${JSON.stringify(compte)}. ${bib.nombre} recettes dans la base.`);
