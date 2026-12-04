// Ajoute des recettes de Wikibooks par lots : au début (en ordre), puis 5 par jour (mélangées,
// pour avoir des plats de pays différents chaque jour).
import type { Bibliotheque, Issue } from './bibliotheque.js';
import type { Extracteur } from './extraction.js';
import { pagesWikibooks, texteWikibooks, urlWikibooks, type Telecharger } from './sources.js';

/** Mélange stable : le même jour donne le même ordre, un autre jour un autre ordre. */
export function melanger<T>(liste: T[], graine: string): T[] {
  let h = 2166136261;
  for (const c of graine) h = Math.imul(h ^ c.charCodeAt(0), 16777619);
  const suivant = () => ((h = Math.imul(h ^ (h >>> 15), 2246822507) >>> 0) / 2 ** 32);
  const l = [...liste];
  for (let i = l.length - 1; i > 0; i--) {
    const j = Math.floor(suivant() * (i + 1));
    [l[i], l[j]] = [l[j]!, l[i]!];
  }
  return l;
}

export type Compte = Record<Issue | 'erreur', number>;

export async function ajouterDepuisWikibooks(
  bib: Bibliotheque,
  extraire: Extracteur,
  t: Telecharger,
  { max = 5, graine, pauseMs = 500, journal = (_: string) => {} }: { max?: number; graine?: string; pauseMs?: number; journal?: (l: string) => void } = {},
): Promise<Compte> {
  const compte: Compte = { ajoutee: 0, 'deja-connue': 0, 'pas-une-recette': 0, erreur: 0 };
  const pages = await pagesWikibooks(t);
  for (const titre of graine ? melanger(pages, graine) : pages) {
    if (compte.ajoutee >= max) break;
    const url = urlWikibooks(titre);
    if (bib.dejaLue(url)) continue;
    try {
      const texte = await texteWikibooks(t, titre);
      if (texte.length < 200) continue;
      const issue = await bib.ajouter(texte, { nom: 'Wikibooks Cookbook', url, licence: 'CC BY-SA 4.0' }, 'w', extraire, t);
      compte[issue]++;
      journal(`${issue.padEnd(16)} ${titre}`);
    } catch (e) {
      compte.erreur++;
      journal(`erreur           ${titre} : ${(e as Error).message}`);
    }
    if (pauseMs > 0) await new Promise((r) => setTimeout(r, pauseMs));
  }
  return compte;
}
