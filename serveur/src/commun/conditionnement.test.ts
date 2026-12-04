import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { lireContenu, texteConditionnement } from './conditionnement.js';
import { contenuPourRecette, trouverIngredient } from './correspondance.js';
import type { Ingredient } from './types.js';

const lire = (nom: string, poids = false) => {
  const c = lireContenu(nom, poids);
  return c && texteConditionnement(c);
};

describe('conditionnement lu dans le nom', () => {
  it('masses, volumes, lots et pièces', () => {
    assert.equal(lire('Riz Long Grain Carrefour 1Kg'), '1 kg');
    assert.equal(lire('Pâtes Penne Rigate 500g'), '500 g');
    assert.equal(lire('Huile d’Olive Vierge Extra 75cl'), '750 ml');
    assert.equal(lire('Lait Demi Écrémé Délice 1L'), '1 L');
    assert.equal(lire('Yaourt Nature 4x125g'), '500 g');
    assert.equal(lire('Eau Minérale 6 x 1,5 L'), '9 L');
    assert.equal(lire('Œufs Frais x6'), '6 pièces');
    assert.equal(lire('Plateau 30 œufs'), '30 pièces');
    assert.equal(lire('Thon à l’huile 160 gr'), '160 g');
  });

  it('vendu au poids : prix pour 1 kg ; sans indication : null', () => {
    assert.equal(lire('Tomates rondes', true), '1 kg');
    assert.equal(lire('Brosse WC'), null);
  });
});

describe('produit → ingrédient', () => {
  const ingredients: Ingredient[] = [
    { id: 'tomate', nom: 'Tomates fraîches', rayon: 'Fruits et légumes', kcalPour100g: 18 },
    { id: 'riz', nom: 'Riz', rayon: 'Épicerie', kcalPour100g: 350 },
    { id: 'huile-olive', nom: 'Huile d’olive', rayon: 'Épicerie', kcalPour100g: 900 },
    { id: 'oeuf', nom: 'Œufs', rayon: 'Crèmerie', kcalPour100g: 145 },
    { id: 'lait', nom: 'Lait demi-écrémé', rayon: 'Crèmerie', kcalPour100g: 46 },
  ];
  const unites = new Map([['oeuf', 'pièce' as const], ['tomate', 'g' as const], ['lait', 'ml' as const]]);
  const trouver = (nom: string, poids = false, categories = ['Le marché']) =>
    trouverIngredient(nom, categories, lireContenu(nom, poids), ingredients, unites);

  it('reconnaît le produit simple', () => {
    assert.equal(trouver('Tomates rondes', true), 'tomate');
    assert.equal(trouver('Riz Long Grain Carrefour 1Kg'), 'riz');
    assert.equal(trouver('Huile d’Olive Vierge Extra 75cl'), 'huile-olive');
    assert.equal(trouver('Œufs Frais x6'), 'oeuf');
    assert.equal(trouver('Lait Demi Écrémé Délice 1L'), 'lait');
  });

  it('refuse les produits transformés, non alimentaires, ou sans unité utilisable', () => {
    assert.equal(trouver('Tomate Concentrée Double 400g'), null);
    assert.equal(trouver('Sauce Tomate Basilic 350g'), null);
    assert.equal(trouver('Riz au lait chocolat 4x100g'), null);
    assert.equal(trouver('Brosse WC', false, ['Entretien et Nettoyage']), null);
    assert.equal(trouver('Œufs en chocolat 100g'), null);
    assert.equal(trouver('Tomates cerises'), null); // ni poids ni pièces dans le nom
  });
});

describe('produit → ingrédient : noms réels du magasin', () => {
  const ingredients: Ingredient[] = [
    { id: 'tomate', nom: 'Tomates fraîches', rayon: 'Fruits et légumes', kcalPour100g: 18, grammesParPiece: 120 },
    { id: 'tomate-cerise', nom: 'Tomates cerises', rayon: 'Fruits et légumes', kcalPour100g: 18, grammesParPiece: 15 },
    { id: 'concentre-tomate', nom: 'Concentré de tomate', rayon: 'Épicerie', kcalPour100g: 80 },
    { id: 'pomme', nom: 'Pommes', rayon: 'Fruits et légumes', kcalPour100g: 52, grammesParPiece: 150 },
    { id: 'pomme-de-terre', nom: 'Pommes de terre', rayon: 'Fruits et légumes', kcalPour100g: 77 },
    { id: 'oignon', nom: 'Oignon', rayon: 'Fruits et légumes', kcalPour100g: 40, grammesParPiece: 110 },
    { id: 'lentilles', nom: 'Lentilles corail', rayon: 'Épicerie', kcalPour100g: 350 },
    { id: 'yaourt', nom: 'Yaourt nature', rayon: 'Crèmerie', kcalPour100g: 60 },
    { id: 'riz', nom: 'Riz', rayon: 'Épicerie', kcalPour100g: 350 },
  ];
  const unites = new Map<string, 'g' | 'pièce' | 'pot'>([
    ['tomate', 'pièce'], ['tomate-cerise', 'g'], ['pomme', 'pièce'], ['pomme-de-terre', 'pièce'], ['oignon', 'pièce'], ['yaourt', 'pot'],
  ]);
  const trouver = (nom: string, poids = false, marque?: string) =>
    trouverIngredient(nom, ['Le marché'], lireContenu(nom, poids), ingredients, unites, marque);

  it('pluriel, marque et mots vides du début ignorés', () => {
    assert.equal(trouver('Oignons rouges', true), 'oignon');
    assert.equal(trouver('Lentilles 1kg'), 'lentilles');
    assert.equal(trouver('Carrefour Bio Riz basmati 1kg'), 'riz');
    assert.equal(trouver('Sicam Double concentré de tomate 400g', false, 'Sicam'), 'concentre-tomate');
    assert.equal(trouver('Tomates cerises 250g'), 'tomate-cerise');
    assert.equal(trouver('Yaourt nature 4x125g'), 'yaourt');
  });

  it('vendu au kilo, compté en pièces dans les recettes : accepté si le poids d’une pièce est connu', () => {
    assert.equal(trouver('Tomates rondes', true), 'tomate');
    assert.equal(trouver('Pommes Golden', true), 'pomme');
    // Les recettes comptent les pommes de terre en pièces sans poids connu : refusé, et jamais « pomme ».
    assert.equal(trouver('Pommes de terre', true), null);
    assert.deepEqual(contenuPourRecette({ quantite: 1000, unite: 'g' }, 'pièce', ingredients[0]), { quantite: 8, unite: 'pièce' });
    assert.deepEqual(contenuPourRecette({ quantite: 500, unite: 'g' }, 'pot'), { quantite: 4, unite: 'pièce' });
  });

  it('un produit transformé reste refusé, sauf si l’ingrédient l’est lui-même', () => {
    assert.equal(trouver('Tomates séchées sauce 200g'), null);
    assert.equal(trouver('Riz au lait chocolat 4x100g'), null);
  });
});
