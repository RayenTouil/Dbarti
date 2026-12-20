// Donne une photo libre (Wikimedia Commons, avec auteur et licence) à chaque ingrédient puis à chaque
// recette. Un plat sans photo trouvée prend celle de son ingrédient principal.
//   npm run photos -- --max=2000   (nombre maximal de recherches sur Commons)
import { readFileSync } from 'node:fs';

import { normaliser } from '../commun/correspondance.js';
import type { Ingredient, Recette } from '../commun/types.js';
import { configIA } from '../ia/modele.js';
import { jugePhoto, premiereBonnePhoto } from '../ia/vision.js';
import { lirePhotosChoisies, photoDeSecours, recherches, type Photo } from '../recettes/photos.js';
import { photoCommons, photoFichierCommons, photosCommons, telechargerJson } from '../recettes/sources.js';
import { contact, exiger, option, stockage } from './commun.js';

exiger('GOOGLE_APPLICATION_CREDENTIALS');
const s = stockage();
const t = telechargerJson(contact());
let budget = option('max', 100);
// Wikimedia limite les robots : une recherche toutes les 1,5 s environ.
const pause = () => new Promise((ok) => setTimeout(ok, 1500));
let erreurs = 0;
/** Recherche faite et répondue. (`true`, les anciennes : Commons était parfois trop occupé, elles ne comptent pas.) */
const CHERCHEE = 2;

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
type IngredientPhoto = Ingredient & { photoUrl?: string; photo?: Omit<Photo, 'url'>; photoCherchee?: boolean | number };
const ingredients = new Map([...(await s.lire('ingredients')).entries()].map(([id, i]) => [id, i as unknown as IngredientPhoto]));
let ing = 0;
for (const i of ingredients.values()) {
  if (i.photoUrl || i.photoCherchee === CHERCHEE || budget <= 0) continue;
  const p = await chercher(i.nomPhoto ?? i.nom);
  if (p === undefined) continue;
  const maj = p ? { ...enPhoto(p), photoCherchee: CHERCHEE } : { photoCherchee: CHERCHEE };
  await s.ecrire('ingredients', [[i.id, maj]]);
  Object.assign(i, maj);
  if (p) ing++;
  console.log(`${p ? 'photo   ' : 'aucune  '} ingrédient ${i.nom}`);
}

// 2. Les recettes : leur propre photo, sinon celle de leur ingrédient principal.
type RecettePhoto = Recette & { nomPhoto?: string; photoCherchee?: boolean | number; photoDe?: string; photoChoisie?: string; photoJugee?: string };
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
  const maj = { ...enPhoto(p), photoDe: 'ingredient' in p ? p.ingredient : null, photoChoisie: choix, photoCherchee: CHERCHEE };
  await s.ecrire('recettes', [[r.id, maj]]);
  Object.assign(r, maj);
  corrigees++;
  console.log(`choisie  ${r.titre}`);
}
console.log(`Photos choisies par l'équipe : ${corrigees} appliquée(s).`);

// 2b. Les plats sans photo à eux.
let propres = 0, secours = 0, sans = 0;
for (const r of recettes) {
  // Déjà une photo : on garde, sauf une photo de secours dont le plat n'a pas encore été cherché.
  const cherchee = r.photoCherchee === CHERCHEE || !!r.photoChoisie;
  if (r.photoUrl && (!r.photoDe || cherchee)) continue;
  let p: Photo | null | undefined = null;
  if (!cherchee && budget > 0) p = await chercher(r.nomPhoto ?? r.titre);
  if (p) {
    const maj = { ...enPhoto(p), photoDe: null, photoCherchee: CHERCHEE };
    await s.ecrire('recettes', [[r.id, maj]]);
    Object.assign(r, maj);
    propres++;
    console.log(`photo    ${r.titre}`);
    continue;
  }
  const d = photoDeSecours(r.lignes ?? [], ingredients);
  // Cherchée pour de bon seulement si Commons a répondu (sinon on réessaie la nuit suivante).
  const essaye = cherchee || (p === null && budget > 0);
  if (d) {
    await s.ecrire('recettes', [[r.id, { ...enPhoto(d), photoDe: d.ingredient, photoCherchee: essaye ? CHERCHEE : null }]]);
    Object.assign(r, { photoUrl: d.url, photoDe: d.ingredient });
    secours++;
    console.log(`secours  ${r.titre} (${d.ingredient})`);
  } else {
    if (essaye) await s.ecrire('recettes', [[r.id, { photoCherchee: CHERCHEE }]]);
    sans++;
  }
}

// 2c. L'IA regarde les photos trouvées par la recherche automatique : mauvais plat ou photo laide, elle cherche mieux.
// Sans bonne photo, l'application dessine une assiette avec les ingrédients du plat (`photoDe`).
const config = configIA();
if (config?.nom === 'Groq') {
  const juger = jugePhoto(config);
  let bonnes = 0, remplacees = 0;
  for (const r of recettes) {
    if (!(r.id.startsWith('w-') || r.photoCherchee === CHERCHEE) || r.photoChoisie || r.photoDe || !r.photoUrl || r.photoJugee === r.photoUrl || budget <= 0) continue;
    budget--;
    const actuelle = await juger(r.titre, r.photoUrl);
    if (actuelle === null) continue; // pas d'avis : la nuit prochaine
    let maj: Record<string, unknown> = { photoJugee: r.photoUrl };
    if (actuelle) bonnes++;
    else {
      const autres = (await photosCommons(t, r.nomPhoto ?? r.titre).catch(() => [])).filter((p) => p.url !== r.photoUrl).slice(0, 4);
      await pause();
      const { photo, attente } = await premiereBonnePhoto(r.titre, autres, juger);
      if (!photo && attente) continue;
      const d = photo ? null : photoDeSecours(r.lignes ?? [], ingredients);
      if (photo) maj = { ...enPhoto(photo), photoJugee: photo.url, photoDe: null, photoCherchee: CHERCHEE };
      else if (d) maj = { ...enPhoto(d), photoDe: d.ingredient, photoCherchee: CHERCHEE };
      remplacees++;
      console.log(`refusée  ${r.titre} → ${photo ? photo.page : 'assiette d’ingrédients'}`);
    }
    await s.ecrire('recettes', [[r.id, maj]]);
    Object.assign(r, maj);
  }
  console.log(`Photos regardées par l'IA : ${bonnes} bonne(s), ${remplacees} remplacée(s).`);
}

if (erreurs > 20) {
  console.error(`${erreurs} recherches sans réponse de Commons : relancez plus tard.`);
  process.exitCode = 1;
}
console.log(`Ingrédients : ${ing} photo(s). Recettes : ${propres} photo(s) du plat, ${secours} de l'ingrédient principal, ${sans} sans photo.`);
