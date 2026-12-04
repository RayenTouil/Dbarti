// Cherche une photo libre (Wikimedia Commons) pour les recettes qui n'en ont pas.
//   npm run photos -- --max=600
import type { Recette } from '../commun/types.js';
import { photoCommons, telechargerJson } from '../recettes/sources.js';
import { contact, exiger, option, stockage } from './commun.js';

exiger('GOOGLE_APPLICATION_CREDENTIALS');
const s = stockage();
const t = telechargerJson(contact());
const sansPhoto = [...(await s.lire('recettes')).values()]
  .map((r) => r as unknown as Recette & { nomPhoto?: string; photoCherchee?: boolean })
  .filter((r) => !r.photoUrl && !r.photoCherchee)
  .slice(0, option('max', 100));
let trouvees = 0;
for (const r of sansPhoto) {
  const p = await photoCommons(t, r.nomPhoto ?? r.titre).catch(() => null);
  await s.ecrire('recettes', [[r.id, p
    ? { photoUrl: p.url, photo: { auteur: p.auteur, licence: p.licence, page: p.page }, photoCherchee: true }
    : { photoCherchee: true }]]);
  if (p) trouvees++;
  console.log(`${p ? 'photo   ' : 'aucune  '} ${r.titre}`);
  await new Promise((ok) => setTimeout(ok, 400));
}
console.log(`${trouvees} photo(s) trouvée(s) sur ${sansPhoto.length} recettes.`);
