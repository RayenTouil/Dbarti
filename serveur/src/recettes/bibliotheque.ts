// La base des recettes : évite les doublons, ajoute les nouveaux ingrédients, puis la recette et sa photo.
import { identifiant } from '../commun/regles.js';
import type { Stockage } from '../commun/stockage.js';
import type { Ingredient, Recette } from '../commun/types.js';
import { doublonDe } from './doublons.js';
import { construireRecette, type Extracteur } from './extraction.js';
import { photoCommons, type Telecharger } from './sources.js';

export type Issue = 'ajoutee' | 'deja-connue' | 'pas-une-recette';

export class Bibliotheque {
  private constructor(
    private readonly stockage: Stockage,
    readonly ingredients: Map<string, Ingredient>,
    private readonly ids: Set<string>,
    private readonly sources: Set<string>,
    private readonly titres: Set<string>,
    private readonly plats: Pick<Recette, 'titre' | 'lignes'>[],
  ) {}

  static async ouvrir(stockage: Stockage): Promise<Bibliotheque> {
    const ingredients = new Map([...(await stockage.lire('ingredients'))].map(([id, d]) => [id, d as unknown as Ingredient]));
    const recettes = [...(await stockage.lire('recettes')).values()] as unknown as Recette[];
    return new Bibliotheque(
      stockage,
      ingredients,
      new Set(recettes.map((r) => r.id)),
      new Set(recettes.flatMap((r) => (r.source ? [r.source.url] : []))),
      new Set(recettes.map((r) => identifiant(r.titre))),
      recettes.filter((r) => r.titre && r.lignes),
    );
  }

  get nombre(): number {
    return this.ids.size;
  }

  /** Titres déjà connus (pour demander d'autres recettes). */
  get titresConnus(): string[] {
    return [...this.titres];
  }

  dejaLue(url: string): boolean {
    return this.sources.has(url);
  }

  async ajouter(
    texte: string,
    source: NonNullable<Recette['source']>,
    prefixe: string,
    extraire: Extracteur,
    telecharger?: Telecharger,
  ): Promise<Issue> {
    if (this.sources.has(source.url)) return 'deja-connue';
    const extrait = await extraire(texte, [...this.ingredients.values()]);
    const r = extrait && construireRecette(extrait, source, this.ingredients, prefixe);
    this.sources.add(source.url);
    if (!r) return 'pas-une-recette';
    if (this.ids.has(r.recette.id) || this.titres.has(identifiant(r.recette.titre))) return 'deja-connue';
    const tous = new Map([...this.ingredients, ...r.nouveaux.map((i) => [i.id, i] as const)]);
    if (doublonDe(r.recette, this.plats, tous)) return 'deja-connue'; // le même plat sous un autre nom
    const photo = telecharger && extrait ? await photoCommons(telecharger, extrait.nomPourPhoto).catch(() => null) : null;
    if (photo) {
      r.recette.photoUrl = photo.url;
      r.recette.photo = { auteur: photo.auteur, licence: photo.licence, page: photo.page };
    }
    await this.stockage.ecrire('ingredients', r.nouveaux.map((i) => [i.id, { ...i }] as const));
    for (const i of r.nouveaux) this.ingredients.set(i.id, i);
    await this.stockage.ecrire('recettes', [[r.recette.id, { ...r.recette }]]);
    this.ids.add(r.recette.id);
    this.titres.add(identifiant(r.recette.titre));
    this.plats.push(r.recette);
    return 'ajoutee';
  }
}
