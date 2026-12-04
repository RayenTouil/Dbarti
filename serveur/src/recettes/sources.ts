// Où trouver des recettes : le livre de cuisine Wikibooks (licence CC BY-SA) pour le départ,
// et les photos libres de Wikimedia Commons. Les deux API demandent un User-Agent avec un contact.

export type Telecharger = (url: string) => Promise<unknown>;

export function telechargerJson(contact: string): Telecharger {
  return async (url) => {
    const r = await fetch(url, { headers: { 'User-Agent': `DbartiBot/1.0 (${contact})` } });
    if (!r.ok) throw new Error(`${new URL(url).host} a répondu ${r.status}`);
    return r.json();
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
      imageinfo?: Array<{
        thumburl?: string;
        descriptionurl: string;
        extmetadata?: Record<string, { value?: string }>;
      }>;
    }>;
  };
}

/** Une photo libre du plat sur Wikimedia Commons, avec son auteur et sa licence ; ou null. */
export async function photoCommons(
  telecharger: Telecharger,
  plat: string,
): Promise<{ url: string; auteur: string; licence: string; page: string } | null> {
  const url = `https://commons.wikimedia.org/w/api.php?action=query&format=json&generator=search&gsrnamespace=6&gsrlimit=8&gsrsearch=${encodeURIComponent(`${plat} food filetype:bitmap`)}&prop=imageinfo&iiprop=url|extmetadata&iiurlwidth=640`;
  const r = (await telecharger(url)) as ImagesCommons;
  for (const p of Object.values(r.query?.pages ?? {})) {
    const info = p.imageinfo?.[0];
    const licence = info?.extmetadata?.LicenseShortName?.value ?? '';
    if (!info?.thumburl || !LICENCES_LIBRES.test(licence)) continue;
    const auteur = (info.extmetadata?.Artist?.value ?? 'auteur inconnu').replace(/<[^>]+>/g, '').trim();
    return { url: info.thumburl, auteur, licence, page: info.descriptionurl };
  }
  return null;
}
