// Chaque jour : 5 nouvelles recettes du monde, trouvées sur le web par Claude.
//   npm run recettes:du-jour -- --nombre=5
import { client, extracteurClaude } from '../recettes/claude.js';
import { Bibliotheque } from '../recettes/bibliotheque.js';
import { chercheurClaude } from '../recettes/du-jour.js';
import { telechargerJson } from '../recettes/sources.js';
import { contact, exiger, option, stockage } from './commun.js';

exiger('GOOGLE_APPLICATION_CREDENTIALS');
exiger('ANTHROPIC_API_KEY');
const nombre = option('nombre', 5);
const c = client();
const bib = await Bibliotheque.ouvrir(stockage());
const trouvees = await chercheurClaude(c)(bib.titresConnus, nombre + 3); // quelques-unes en plus : certaines seront refusées
const extraire = extracteurClaude(c);
let ajoutees = 0;
for (const r of trouvees) {
  if (ajoutees >= nombre) break;
  const issue = await bib
    .ajouter(r.texte, { nom: r.nom, url: r.url }, 'j', extraire, telechargerJson(contact()))
    .catch((e: Error) => `erreur : ${e.message}`);
  if (issue === 'ajoutee') ajoutees++;
  console.log(`${issue.padEnd(16)} ${r.url}`);
}
console.log(`${ajoutees} recette(s) ajoutée(s). ${bib.nombre} recettes dans la base.`);
if (ajoutees === 0) process.exitCode = 1;
