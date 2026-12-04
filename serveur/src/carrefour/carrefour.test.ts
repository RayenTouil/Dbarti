import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { StockageMemoire } from '../commun/stockage.js';
import type { Ingredient } from '../commun/types.js';
import { enregistrerCatalogue } from './catalogue.js';
import { collecterCarrefour, lireProduit, type Requete } from './collecte.js';

// Forme réelle d'une réponse du site (relevée le 4 décembre 2026), avec des produits d'exemple.
const produitSite = (sku: string, name: string, prix: number, extra: Record<string, unknown> = {}) => ({
  sku,
  name,
  stock_status: 'IN_STOCK',
  small_image: { url: `https://back.carrefour.tn/media/catalog/product/cache/x/${sku}.webp` },
  price_range: { minimum_price: { final_price: { value: prix, currency: 'TND' } } },
  categories: [{ name: 'Le marché' }, { name: 'Légumes' }],
  extraData: { sold_by_weight_attribute: null, brand: { title: 'Carrefour' } },
  ...extra,
});

function site(pages: Record<string, unknown[][]>): { requete: Requete; demandes: unknown[] } {
  const demandes: unknown[] = [];
  const requete: Requete = async ({ variables }) => {
    demandes.push(variables);
    const liste = pages[variables.uid as string] ?? [[]];
    return { data: { products: { page_info: { total_pages: liste.length }, items: liste[(variables.page as number) - 1] } } };
  };
  return { requete, demandes };
}

const ingredients: Ingredient[] = [
  { id: 'tomate', nom: 'Tomates fraîches', rayon: 'Fruits et légumes', kcalPour100g: 18 },
  { id: 'riz', nom: 'Riz', rayon: 'Épicerie', kcalPour100g: 350 },
];

describe('collecte carrefour.tn', () => {
  it('lit toutes les pages de chaque rayon, une seule fois chaque produit', async () => {
    const { requete, demandes } = site({
      A: [[produitSite('1', 'Riz Long Grain 1Kg', 3.2)], [produitSite('2', 'Tomates rondes', 1.65, { extraData: { sold_by_weight_attribute: '1' } })]],
      B: [[produitSite('1', 'Riz Long Grain 1Kg', 3.2)]],
    });
    const p = await collecterCarrefour(requete, { rayons: [{ uid: 'A', nom: 'Épicerie' }, { uid: 'B', nom: 'Autre' }], pauseMs: 0 });
    assert.equal(demandes.length, 3);
    assert.deepEqual(p.map((x) => [x.libelle, x.conditionnement, x.prixDT]), [['Riz Long Grain 1Kg', '1 kg', 3.2], ['Tomates rondes', '1 kg', 1.65]]);
    assert.match(p[0]!.photoUrl!, /1\.webp$/);
  });

  it('une erreur du site arrête la collecte', async () => {
    const requete: Requete = async () => ({ errors: [{ message: 'Internal' }] });
    await assert.rejects(collecterCarrefour(requete, { pauseMs: 0 }), /Carrefour : Internal/);
  });

  it('nom sans poids : le poids de la fiche produit sert (kg, ou g si grand)', () => {
    assert.equal(lireProduit(produitSite('4', 'Lentilles rouges', 4.2, { weight: 0.5 }), 'Épicerie').conditionnement, '500 g');
    assert.equal(lireProduit(produitSite('5', 'Pois chiches', 3.9, { weight: 400 }), 'Épicerie').conditionnement, '400 g');
    assert.equal(lireProduit(produitSite('6', 'Merguez', 9, { weight: 0 }), 'Épicerie').conditionnement, null);
    // Le poids dans le nom reste prioritaire.
    assert.equal(lireProduit(produitSite('7', 'Riz 1Kg', 3, { weight: 1.02 }), 'Épicerie').conditionnement, '1 kg');
  });

  it('si le site refuse le champ du poids, la collecte continue sans lui', async () => {
    const requetes: string[] = [];
    const requete: Requete = async ({ query }) => {
      requetes.push(query);
      return query.includes('PhysicalProductInterface')
        ? { errors: [{ message: 'Cannot query field "weight"' }] }
        : { data: { products: { page_info: { total_pages: 1 }, items: [produitSite('1', 'Riz 1Kg', 3)] } } };
    };
    const p = await collecterCarrefour(requete, { rayons: [{ uid: 'A', nom: 'Épicerie' }, { uid: 'B', nom: 'Autre' }], pauseMs: 0 });
    assert.equal(p.length, 1);
    assert.deepEqual(requetes.map((q) => q.includes('PhysicalProductInterface')), [true, false, false]);
  });

  it('produit en rupture : indisponible', () => {
    assert.equal(lireProduit(produitSite('3', 'Riz 1Kg', 3, { stock_status: 'OUT_OF_STOCK' }), 'Épicerie').disponible, false);
  });
});

describe('enregistrement du catalogue', () => {
  const produits = () => [
    lireProduit(produitSite('1', 'Riz Long Grain 1Kg', 3.2), 'Épicerie Salée'),
    lireProduit(produitSite('2', 'Tomates rondes', 1.65, { extraData: { sold_by_weight_attribute: '1' } }), 'Le marché'),
    lireProduit(produitSite('3', 'Ketchup 500g', 4.5), 'Épicerie Salée'),
  ];

  it('tous les produits dans la base, ceux des recettes dans le catalogue de l’application', async () => {
    const s = new StockageMemoire();
    const b = await enregistrerCatalogue(s, 'carrefour', produits(), ingredients, new Map());
    assert.deepEqual(b, { lus: 3, relies: 2, ecrits: 3, disparus: 0 });
    assert.equal(s.collections.get('produits_carrefour')!.size, 3);
    assert.deepEqual([...s.collections.get('catalogues/carrefour/produits')!.keys()], ['1', '2']);
    assert.equal(s.collections.get('catalogues/carrefour/produits')!.get('2')!.ingredient, 'tomate');
  });

  it('la collecte suivante n’écrit que les changements ; un produit disparu devient indisponible', async () => {
    const s = new StockageMemoire();
    await enregistrerCatalogue(s, 'carrefour', produits(), ingredients, new Map());
    const avant = s.ecritures;
    const suivante = produits().filter((p) => p.reference !== '2');
    suivante[0]!.prixDT = 3.45;
    const b = await enregistrerCatalogue(s, 'carrefour', suivante, ingredients, new Map());
    assert.equal(b.ecrits, 2);
    assert.equal(s.collections.get('catalogues/carrefour/produits')!.get('1')!.prixDT, 3.45);
    assert.equal(s.collections.get('catalogues/carrefour/produits')!.get('2')!.disponible, false);
    assert.ok(s.ecritures - avant <= 6);
  });

  it('une collecte qui rapporte moins de la moitié des produits n’écrit rien', async () => {
    const s = new StockageMemoire();
    const beaucoup = Array.from({ length: 200 }, (_, i) => lireProduit(produitSite(`${i}`, `Riz ${i} 1Kg`, 3), 'Épicerie'));
    await enregistrerCatalogue(s, 'carrefour', beaucoup, ingredients, new Map());
    await assert.rejects(enregistrerCatalogue(s, 'carrefour', beaucoup.slice(0, 50), ingredients, new Map()), /incomplète/);
  });

  it('l’IA peut relier les produits que les règles n’ont pas reconnus', async () => {
    const s = new StockageMemoire();
    const p = [lireProduit(produitSite('9', 'Basmati Royal 5kg', 30), 'Épicerie Salée')];
    await enregistrerCatalogue(s, 'carrefour', p, ingredients, new Map(), async (l) => new Map(l.map((x) => [x.reference, 'riz'])));
    assert.equal(s.collections.get('catalogues/carrefour/produits')!.get('9')!.ingredient, 'riz');
  });
});
