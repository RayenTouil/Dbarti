import 'package:dbarti/modeles/enumerations.dart';
import 'package:dbarti/modeles/profil_nutritionnel.dart';
import 'package:dbarti/outils/recherche.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aide.dart';

void main() {
  group('Recherche de recettes', () {
    test('sans accent ni majuscule, sur le titre et les ingrédients', () async {
      final d = await preparer();
      Set<String> ids(String texte) => {for (final r in chercherRecettes(d.depot.recettes, texte: texte)) r.id};
      expect(ids('CURRY'), {'r-curry'});
      expect(ids('mediterraneenne'), containsAll(['r-grecque', 'r-dorade']));
      expect(ids('thon'), containsAll(['r-penne-thon', 'r-pizza-thon']));
      expect(ids('  '), hasLength(22));
      expect(ids('zzz'), isEmpty);
    });

    test('filtre par cuisine', () async {
      final d = await preparer();
      final l = chercherRecettes(d.depot.recettes, cuisine: 'Mexicaine');
      expect(l.map((r) => r.id), unorderedEquals(['r-wrap-poulet', 'r-chili']));
    });
  });

  group('Recettes sûres pour la famille', () {
    test('ni allergène, ni aliment exclu, ni appareil impossible à remplacer', () async {
      final d = await preparer();
      final p = (await inscrireYasmine(d)).profil!;
      final sures = await d.planning.recettesSures(p);
      final ids = sures.map((r) => r.id);
      expect(sures.any((r) => r.contientAllergene(p.allergies) || r.contientIngredient(p.exclus)), isFalse);
      expect(ids, contains('r-curry')); // mixeur absent, mais remplacé par une fourchette
      expect(ids, isNot(contains('r-nouilles-cacahuete')));
      expect(ids, isNot(contains('r-pizza-thon'))); // four absent, aucune méthode
    });

    test('allergie au poisson : thon et dorade sont retirés', () async {
      final d = await preparer();
      final p = (await inscrireYasmine(d)).profil!..allergies = [Allergene.poisson];
      final ids = (await d.planning.recettesSures(p)).map((r) => r.id).toSet();
      expect(ids.intersection({'r-penne-thon', 'r-pizza-thon', 'r-dorade'}), isEmpty);
      expect(d.depot.recette('r-dorade').contientAllergene([Allergene.poisson]), isTrue);
    });
  });

  group('Calories en direct', () {
    test('vide tant qu’une réponse manque, puis la même valeur que le calcul final', () {
      final p = ProfilNutritionnel()..age = 21;
      expect(p.besoinEstime, isNull);
      p
        ..sexe = Sexe.femme
        ..tailleCm = 165
        ..poidsKg = 58
        ..activite = NiveauActivite.moderementActif;
      expect(p.besoinEstime, 2090);
      expect(p.calculerBesoin(), 2090);
      p.age = 12; // hors limites
      expect(p.besoinEstime, isNull);
    });
  });
}
