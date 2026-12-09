// Donne une photo libre (Wikimedia Commons, avec auteur et licence) à chaque ingrédient puis à chaque
// recette. Un plat sans photo trouvée prend celle de son ingrédient principal.
//   npm run photos -- --max=2000   (nombre maximal de recherches sur Commons)
import { readFileSync } from 'node:fs';

import { normaliser } from '../commun/correspondance.js';
import type { Ingredient, Recette } from '../commun/types.js';
import { lirePhotosChoisies, photoDeSecours, recherches, type Photo } from '../recettes/photos.js';
import { photoCommons, photoFichierCommons, telechargerJson } from '../recettes/sources.js';
import { contact, exiger, option, stockage } from './commun.js';

exiger('GOOGLE_APPLICATION_CREDENTIALS');
const s = stockage();
const t = telechargerJson(contact());
let budget = option('max', 100);
// Wikimedia limite les robots : une recherche toutes les 1,5 s environ.
const pause = () => new Promise((ok) => setTimeout(ok, 1500));
let erreurs = 0;

/** La photo ; null si aucune ; undefined si Commons n'a pas répondu (on réessaiera la nuit suivante). */
async function chercher(nom: string): Promise<Photo | null | undefined> {
  for (const q of recherches(nom)) {
    if (budget-- <= 0) return null;
    const p = await photoCommons(t, q).catch((e) => {
      erreurs++;
      console.warn(`erreur    ${q} : ${e}`);
      return undefined;
    });
    await pause();
    if (p === undefined) return undefined;
    if (p) return p;
  }
  return null;
}

const enPhoto = (p: Photo) => ({ photoUrl: p.url, photo: { auteur: p.auteur, licence: p.licence, page: p.page } });

// 1. Les ingrédients.
type IngredientPhoto = Ingredient & { photoUrl?: string; photo?: Omit<Photo, 'url'>; photoCherchee?: boolean };
const ingredients = new Map([...(await s.lire('ingredients')).entries()].map(([id, i]) => [id, i as unknown as IngredientPhoto]));
let ing = 0;
for (const i of ingredients.values()) {
  if (i.photoUrl || i.photoCherchee || budget <= 0) continue;
  const p = await chercher(i.nomPhoto ?? i.nom);
  if (p === undefined) continue;
  const maj = p ? { ...enPhoto(p), photoCherchee: true } : { photoCherchee: true };
  await s.ecrire('ingredients', [[i.id, maj]]);
  Object.assign(i, maj);
  if (p) ing++;
  console.log(`${p ? 'photo   ' : 'aucune  '} ingrédient ${i.nom}`);
}

// 2. Les recettes : leur propre photo, sinon celle de leur ingrédient principal.
type RecettePhoto = Recette & { nomPhoto?: string; photoCherchee?: boolean; photoDe?: string; photoChoisie?: string };
const recettes = [...(await s.lire('recettes')).values()].map((r) => r as unknown as RecettePhoto);

// 2a. Les photos choisies par l'équipe (donnees/monde/photos.txt) remplacent celles qui se trompaient de plat.
const choisies = lirePhotosChoisies(readFileSync(new URL('../../donnees/monde/photos.txt', import.meta.url), 'utf8'));
let corrigees = 0;
for (const r of recettes) {
  const choix = choisies.get(normaliser(r.titre));
  if (!choix || r.photoChoisie === choix) continue;
  const p = choix === 'ingrédient' ? photoDeSecours(r.lignes ?? [], ingredients) : await photoFichierCommons(t, choix).catch(() => undefined);
  if (choix !== 'ingrédient') await pause();
  if (!p) {
    console.warn(`choisie  ${r.titre} : ${choix} introuvable ou non libre`);
    continue;
  }
  const maj = { ...enPhoto(p), photoDe: 'ingredient' in p ? p.ingredient : null, photoChoisie: choix, photoCherchee: true };
  await s.ecrire('recettes', [[r.id, maj]]);
  Object.assign(r, maj);
  corrigees++;
  console.log(`choisie  ${r.titre}`);
}
console.log(`Photos choisies par l'équipe : ${corrigees} appliquée(s).`);
let propres = 0, secours = 0, sans = 0;
for (const r of recettes) {
  // Déjà une photo : on garde, sauf une photo de secours dont le plat n'a pas encore été cherché.
  if (r.photoUrl && (!r.photoDe || r.photoCherchee)) continue;
  let p: Photo | null | undefined = null;
  if (!r.photoCherchee && budget > 0) p = await chercher(r.nomPhoto ?? r.titre);
  if (p) {
    await s.ecrire('recettes', [[r.id, { ...enPhoto(p), photoDe: null, photoCherchee: true }]]);
    propres++;
    console.log(`photo    ${r.titre}`);
    continue;
  }
  const d = photoDeSecours(r.lignes ?? [], ingredients);
  // Cherchée pour de bon seulement si Commons a répondu (sinon on réessaie la nuit suivante).
  const essaye = r.photoCherchee || (p === null && budget > 0);
  if (d) {
    await s.ecrire('recettes', [[r.id, { ...enPhoto(d), photoDe: d.ingredient, photoCherchee: essaye }]]);
    secours++;
    console.log(`secours  ${r.titre} (${d.ingredient})`);
  } else {
    if (essaye) await s.ecrire('recettes', [[r.id, { photoCherchee: true }]]);
    sans++;
  }
}
if (erreurs > 20) {
  console.error(`${erreurs} recherches sans réponse de Commons : relancez plus tard.`);
  process.exitCode = 1;
}
console.log(`Ingrédients : ${ing} photo(s). Recettes : ${propres} photo(s) du plat, ${secours} de l'ingrédient principal, ${sans} sans photo.`);
