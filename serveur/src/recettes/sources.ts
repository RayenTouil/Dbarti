// Où trouver des recettes : le livre de cuisine Wikibooks (licence CC BY-SA) pour le départ,
// et les photos libres de Wikimedia Commons. Les deux API demandent un User-Agent avec un contact.

export type Telecharger = (url: string) => Promise<unknown>;

/**
 * Lit un JSON. Si le site demande de ralentir (429, 503), attend ce qu'il dit (ou 30 s, 60 s, 120 s…)
 * et réessaie, jusqu'à 5 fois.
 */
export function telechargerJson(
  contact: string,
  envoyer: typeof fetch = fetch,
  attendre = (ms: number) => new Promise<void>((ok) => setTimeout(ok, ms)),
): Telecharger {
  return async (url) => {
    for (let essai = 0; ; essai++) {
      const r = await envoyer(url, { headers: { 'User-Agent': `DbartiBot/1.0 (${contact})` } });
      if (r.ok) {
        const j = (await r.json()) as { error?: { code?: string } } | null;
        // Commons répond parfois 200 avec « recherche trop occupée » : ce n'est pas « aucun résultat ».
        if (!j?.error) return j;
        if (!/busy|maxlag|ratelimited/.test(j.error.code ?? '') || essai >= 5) throw new Error(`${new URL(url).host} : ${j.error.code}`);
        await attendre(5_000 * (essai + 1));
        continue;
      }
      if ((r.status === 429 || r.status === 503) && essai < 5) {
        const s = Number(r.headers.get('retry-after'));
        await attendre(Number.isFinite(s) && s > 0 ? s * 1000 : 30_000 * 2 ** essai);
        continue;
      }
      throw new Error(`${new URL(url).host} a répondu ${r.status}`);
    }
  };
}

const WIKIBOOKS = 'https://en.wikibooks.org/w/api.php';

interface Membres {
  query?: { categorymembers?: Array<{ title: string }> };
  continue?: { cmcontinue?: string };
}

/** Titres des pages de la catégorie « Recipes » (« Cookbook:Shakshouka »…). */
export async function pagesWikibooks(telecharger: Telecharger, max = 5000): Promise<string[]> {
  const titres: string[] = [];
  let suite: string | undefined;
  do {
    const url = `${WIKIBOOKS}?action=query&list=categorymembers&cmtitle=Category:Recipes&cmtype=page&cmlimit=500&format=json${suite ? `&cmcontinue=${encodeURIComponent(suite)}` : ''}`;
    const r = (await telecharger(url)) as Membres;
    titres.push(...(r.query?.categorymembers ?? []).map((m) => m.title).filter((t) => t.startsWith('Cookbook:')));
    suite = r.continue?.cmcontinue;
  } while (suite && titres.length < max);
  return titres.slice(0, max);
}

interface Contenu {
  query?: { pages?: Record<string, { title: string; revisions?: Array<{ slots?: { main?: { '*'?: string } } }> }> };
}

/** Texte d'une page, sans les modèles ni les liens du wiki. */
export async function texteWikibooks(telecharger: Telecharger, titre: string): Promise<string> {
  const url = `${WIKIBOOKS}?action=query&prop=revisions&rvprop=content&rvslots=main&format=json&titles=${encodeURIComponent(titre)}`;
  const r = (await telecharger(url)) as Contenu;
  const page = Object.values(r.query?.pages ?? {})[0];
  return nettoyerWikitexte(page?.revisions?.[0]?.slots?.main?.['*'] ?? '');
}

export function nettoyerWikitexte(t: string): string {
  return t
    .replace(/\{\{[^{}]*\}\}/g, '')
    .replace(/\[\[(?:File|Image|Category):[^\]]*\]\]/gi, '')
    .replace(/\[\[(?:[^|\]]*\|)?([^\]]*)\]\]/g, '$1')
    .replace(/'''?/g, '')
    .replace(/<[^>]+>/g, '')
    .replace(/\n{3,}/g, '\n\n')
    .trim();
}

export const urlWikibooks = (titre: string) => `https://en.wikibooks.org/wiki/${encodeURIComponent(titre.replace(/ /g, '_'))}`;

const LICENCES_LIBRES = /^(CC0|CC BY(-SA)? \d\.\d|CC BY(-SA)? \d|Public domain|PD)/i;

interface ImagesCommons {
  query?: {
    pages?: Record<string, {
      title?: string;
      index?: number;
      imageinfo?: Array<{
        thumburl?: string;
        descriptionurl: string;
        extmetadata?: Record<string, { value?: string }>;
      }>;
    }>;
  };
}

/** Mots du nom, sans accents ni pluriel : « Chickpeas » → « chickpea ». */
const racines = (t: string) =>
  t.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().split(/[^a-z]+/)
    .filter((m) => m.length > 2 && !['food', 'jpg', 'jpeg', 'png', 'the', 'and', 'with', 'file'].includes(m))
    .map((m) => m.replace(/(es|s)$/, ''));

/** Part des mots recherchés présents dans le nom du fichier (0 à 1). */
export function ressemblance(recherche: string, fichier: string): number {
  const voulus = racines(recherche);
  const titre = racines(fichier).join(' ');
  if (!voulus.length) return 0;
  return voulus.filter((m) => titre.includes(m)).length / voulus.length;
}

/**
 * Une photo libre sur Wikimedia Commons, avec son auteur et sa licence ; ou null.
 * Le nom du fichier doit contenir les mots cherchés (au moins la moitié) : le premier résultat
 * de Commons est souvent une autre chose (« chickpeas » → des petits pois).
 */
export async function photoCommons(telecharger: Telecharger, plat: string): Promise<PhotoCommons | null> {
  return (await photosCommons(telecharger, plat))[0] ?? null;
}

export interface PhotoCommons {
  url: string;
  auteur: string;
  licence: string;
  page: string;
}

/** Toutes les photos libres qui portent le nom du plat, la plus ressemblante d'abord. */
export async function photosCommons(telecharger: Telecharger, plat: string): Promise<PhotoCommons[]> {
  const url = `https://commons.wikimedia.org/w/api.php?action=query&format=json&generator=search&gsrnamespace=6&gsrlimit=15&gsrsearch=${encodeURIComponent(`${plat} food filetype:bitmap`)}&prop=imageinfo&iiprop=url|extmetadata&iiurlwidth=640`;
  const r = (await telecharger(url)) as ImagesCommons;
  const candidates = Object.values(r.query?.pages ?? {})
    .map((p) => ({ p, score: ressemblance(plat, p.title ?? '') }))
    .filter((c) => c.score >= 0.5)
    .sort((a, b) => b.score - a.score || (a.p.index ?? 99) - (b.p.index ?? 99));
  return candidates.flatMap(({ p }) => photoLibre(p.imageinfo?.[0]) ?? []);
}

type InfoImage = NonNullable<NonNullable<NonNullable<ImagesCommons['query']>['pages']>[string]['imageinfo']>[number];

/** La photo si sa licence est libre ; sinon null. */
function photoLibre(info: InfoImage | undefined): { url: string; auteur: string; licence: string; page: string } | null {
  const licence = info?.extmetadata?.LicenseShortName?.value ?? '';
  if (!info?.thumburl || !LICENCES_LIBRES.test(licence)) return null;
  const auteur = (info.extmetadata?.Artist?.value ?? 'auteur inconnu').replace(/<[^>]+>/g, '').trim();
  return { url: info.thumburl, auteur, licence, page: info.descriptionurl };
}

/** Un fichier précis de Wikimedia Commons (« File:Nom.jpg »), choisi par l'équipe ; null si sa licence n'est pas libre. */
export async function photoFichierCommons(
  telecharger: Telecharger,
  fichier: string,
): Promise<{ url: string; auteur: string; licence: string; page: string } | null> {
  const url = `https://commons.wikimedia.org/w/api.php?action=query&format=json&titles=${encodeURIComponent(fichier)}&prop=imageinfo&iiprop=url|extmetadata&iiurlwidth=640`;
  const r = (await telecharger(url)) as ImagesCommons;
  return photoLibre(Object.values(r.query?.pages ?? {})[0]?.imageinfo?.[0]);
}
