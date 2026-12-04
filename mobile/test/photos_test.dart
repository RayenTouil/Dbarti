import 'package:dbarti/composants/assiette.dart';
import 'package:dbarti/modeles/ingredient.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('un ingrédient lu de la base garde sa photo et son crédit', () {
    final i = Ingredient.depuisJson({
      'id': 'tomate',
      'nom': 'Tomates',
      'rayon': 'Fruits et légumes',
      'kcalPour100g': 18,
      'photoUrl': 'https://upload.wikimedia.org/tomate.jpg',
      'photo': {'auteur': 'Jean', 'licence': 'CC BY 4.0', 'page': 'https://commons.wikimedia.org/x'},
    });
    expect(i.photoUrl, 'https://upload.wikimedia.org/tomate.jpg');
    expect(i.creditPhoto, 'Jean, CC BY 4.0');

    final sans = Ingredient.depuisJson({'id': 'sel', 'nom': 'Sel', 'rayon': 'Épicerie', 'kcalPour100g': 0});
    expect(sans.photoUrl, isNull);
    expect(sans.creditPhoto, isNull);
  });

  testWidgets('photo d’ingrédient : rien sans photo, pas d’erreur si le lien échoue', (t) async {
    final avec = Ingredient(id: 't', nom: 'Tomates', rayon: '', kcalPour100g: 18, photoUrl: 'https://exemple.invalid/t.jpg');
    final sans = Ingredient(id: 's', nom: 'Sel', rayon: '', kcalPour100g: 0);
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Row(children: [PhotoIngredient(avec, taille: 36), PhotoIngredient(sans, taille: 36)]),
    ));
    await t.pump();
    expect(find.byType(ClipRRect), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
