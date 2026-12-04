import 'package:dbarti/modeles/catalogue.dart';
import 'package:dbarti/modeles/ingredient.dart';
import 'package:dbarti/modeles/produit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final tomate = Ingredient(id: 'tomate', nom: 'Tomates', rayon: 'Fruits et légumes', kcalPour100g: 18);

  test('vendu au kilo, compté en pièces : le contenu suit les recettes, l’affichage suit le magasin', () {
    final p = Produit(
      reference: '6191',
      libelle: 'Tomates rondes',
      conditionnement: '8 pièces',
      vendu: '1 kg',
      prixDT: 1.65,
      rayon: 'Le marché',
      ingredient: tomate,
    );
    expect(p.contenu, (quantite: 8.0, unite: 'pièce'));
    expect(p.vendu, '1 kg');
    expect(Produit(reference: '1', libelle: 'Riz', conditionnement: '1 kg', prixDT: 3, rayon: '', ingredient: tomate).vendu, '1 kg');

    // 12 tomates → 2 kg achetés.
    final c = Catalogue(dateMiseAJour: DateTime(2026, 12, 4), produits: [p]);
    final choisi = c.rechercherProduit(tomate)!;
    expect((12 / choisi.contenu.quantite).ceil() * choisi.prixDT, 3.30);
  });
}
