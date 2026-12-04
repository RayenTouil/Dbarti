// Collecte du catalogue de carrefour.tn : les produits alimentaires, rayon par rayon.
// Le site publie ses produits par une API GraphQL (Magento) ; on lit les mêmes listes que ses pages,
// lentement (une page à la fois, avec une pause), et seulement les rayons d'aliments.
import { lireContenu, texteConditionnement } from '../commun/conditionnement.js';
import type { Produit } from '../commun/types.js';

/** Envoie une requête GraphQL et renvoie le JSON de la réponse. */
export type Requete = (corps: { query: string; variables: Record<string, unknown> }) => Promise<unknown>;

export const ADRESSE_GRAPHQL = 'https://back.carrefour.tn/graphql';

/** Rayons alimentaires (identifiants des catégories du site, relevés le 4 décembre 2026). */
export const RAYONS_ALIMENTAIRES: ReadonlyArray<{ uid: string; nom: string }> = [
  { uid: 'MzY1OA==', nom: 'Le marché' },
  { uid: 'MzcyNA==', nom: 'Crèmerie et Produits Laitiers' },
  { uid: 'MzgxOA==', nom: 'Épicerie Salée' },
  { uid: 'Mzc4Ng==', nom: 'Épicerie Sucrée' },
  { uid: 'MzY5NA==', nom: 'Surgelés' },
  { uid: 'Mzg2Ng==', nom: 'Bio, Sans Gluten et Diététique' },
  { uid: 'Mzc1Ng==', nom: 'Boissons' },
];

const REQUETE = `query Produits($uid: String!, $page: Int!, $taille: Int!) {
  products(filter: { category_uid: { eq: $uid } }, pageSize: $taille, currentPage: $page) {
    total_count
    page_info { total_pages }
    items {
      sku
      name
      stock_status
      small_image { url }
      price_range { minimum_price { final_price { value } } }
      categories { name }
      extraData { sold_by_weight_attribute brand { title } }
    }
  }
}`;

interface ProduitSite {
  sku: string;
  name: string;
  stock_status?: string;
  small_image?: { url?: string } | null;
  price_range: { minimum_price: { final_price: { value: number } } };
  categories?: Array<{ name: string }> | null;
  extraData?: { sold_by_weight_attribute?: unknown; brand?: { title?: string } | null } | null;
}

interface PageSite {
  data?: { products?: { page_info?: { total_pages?: number }; items?: ProduitSite[] } };
  errors?: Array<{ message: string }>;
}

const vrai = (v: unknown) => v === true || v === 1 || v === '1' || v === 'true' || v === 'Oui';

/** Un produit du site, dans la forme de la base (sans l'ingrédient, choisi ensuite). */
export function lireProduit(p: ProduitSite, rayon: string): Produit {
  const contenu = lireContenu(p.name, vrai(p.extraData?.sold_by_weight_attribute));
  const photo = p.small_image?.url;
  return {
    reference: p.sku,
    libelle: p.name.trim(),
    conditionnement: contenu ? texteConditionnement(contenu) : null,
    prixDT: Math.round(p.price_range.minimum_price.final_price.value * 1000) / 1000,
    rayon,
    categories: (p.categories ?? []).map((c) => c.name),
    ...(photo && !photo.includes('placeholder') ? { photoUrl: photo } : {}),
    ...(p.extraData?.brand?.title ? { marque: p.extraData.brand.title } : {}),
    disponible: p.stock_status !== 'OUT_OF_STOCK',
    ingredient: null,
  };
}

const attendre = (ms: number) => new Promise((r) => setTimeout(r, ms));

/** Tous les produits des rayons alimentaires. Une erreur du site arrête la collecte. */
export async function collecterCarrefour(
  requete: Requete,
  { rayons = RAYONS_ALIMENTAIRES, taille = 48, pauseMs = 1500, journal = (_: string) => {} } = {},
): Promise<Produit[]> {
  const produits = new Map<string, Produit>();
  for (const rayon of rayons) {
    let total = 1;
    for (let page = 1; page <= total; page++) {
      const r = (await requete({ query: REQUETE, variables: { uid: rayon.uid, page, taille } })) as PageSite;
      if (r.errors?.length) throw new Error(`Carrefour : ${r.errors[0]!.message}`);
      const liste = r.data?.products;
      total = Math.min(liste?.page_info?.total_pages ?? 1, 250);
      for (const p of liste?.items ?? []) {
        if (!produits.has(p.sku)) produits.set(p.sku, lireProduit(p, rayon.nom));
      }
      journal(`${rayon.nom} : page ${page}/${total}, ${produits.size} produits`);
      if (pauseMs > 0) await attendre(pauseMs);
    }
  }
  return [...produits.values()];
}

/** Requête HTTP réelle vers le site. [contact] est mis dans l'en-tête User-Agent. */
export function requeteCarrefour(contact: string): Requete {
  return async (corps) => {
    const r = await fetch(ADRESSE_GRAPHQL, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'User-Agent': `DbartiBot/1.0 (${contact})` },
      body: JSON.stringify(corps),
    });
    if (!r.ok) throw new Error(`Carrefour a répondu ${r.status}`);
    return r.json();
  };
}
