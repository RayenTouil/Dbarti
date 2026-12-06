import 'package:dbarti/modeles/enumerations.dart';
import 'package:dbarti/modeles/liste_courses.dart';
import 'package:dbarti/modeles/planning_semaine.dart';
import 'package:dbarti/modeles/repas.dart';
import 'package:dbarti/services/accompagnement.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aide.dart';

void main() {
  group('Rôle des recettes', () {
    test('une salade, une méchouia ou un riz seul ne sont pas des plats principaux', () async {
      final d = await preparer();
      expect(d.depot.recette('r-mechouia').role, RoleRecette.entree);
      expect(d.depot.recette('r-mechouia').estPlatPrincipal, isFalse);
      expect(d.depot.recette('r-riz-oignons').estPlatPrincipal, isFalse);
      expect(d.depot.recette('r-dorade').estPlatPrincipal, isTrue);
      expect(d.depot.recette('r-lentilles').estPlatPrincipal, isTrue, reason: 'soupe de 540 kcal : un repas');
    });
  });

  group('Repas avec accompagnement', () {
    test('les calories du repas additionnent le plat et l’accompagnement', () async {
      final d = await preparer();
      final repas = Repas(jour: aujourdhuiDesTests, type: TypeRepas.dejeuner, portions: 2, recette: d.depot.recette('r-dorade'))
        ..changerAccompagnement(d.depot.recette('r-riz-oignons'));
      expect(repas.kcal, 580 + 660);
      expect(repas.recettes.map((r) => r.id), ['r-dorade', 'r-riz-oignons']);
    });

    test('l’accompagnement est enregistré et relu ; un ancien repas sans accompagnement se relit', () async {
      final d = await preparer();
      final repas = Repas(jour: aujourdhuiDesTests, type: TypeRepas.diner, portions: 1, recette: d.depot.recette('r-dorade'))
        ..changerAccompagnement(d.depot.recette('r-riz-oignons'));
      final relu = Repas.depuisJson(repas.versJson(), d.depot);
      expect(relu.accompagnement?.id, 'r-riz-oignons');
      final ancien = repas.versJson()..remove('accompagnement');
      expect(Repas.depuisJson(ancien, d.depot).accompagnement, isNull);
    });

    test('changer le plat retire l’accompagnement de l’ancien plat', () async {
      final d = await preparer();
      final repas = Repas(jour: aujourdhuiDesTests, type: TypeRepas.diner, portions: 1, recette: d.depot.recette('r-dorade'))
        ..changerAccompagnement(d.depot.recette('r-riz-oignons'));
      repas.changerRecette(d.depot.recette('r-curry'));
      expect(repas.accompagnement, isNull);
      expect(repas.kcal, d.depot.recette('r-curry').kcalParPortion);
    });

    test('la liste de courses contient les ingrédients de l’accompagnement', () async {
      final d = await preparer();
      final repas = [
        for (var i = 0; i < 21; i++)
          Repas(jour: aujourdhuiDesTests, type: TypeRepas.values[i % 3], portions: 1, recette: d.depot.recette('r-dorade')),
      ];
      repas.first.changerAccompagnement(d.depot.recette('r-riz-oignons'));
      final planning = PlanningSemaine(dateDebut: aujourdhuiDesTests, cibleKcalJour: 2000, repas: repas);
      final liste = ListeCourses(catalogue: d.depot.enseigne('carrefour').catalogue)..generer(planning);
      final riz = d.depot.recette('r-riz-oignons').lignes.first.ingredient;
      expect(liste.articles.map((a) => a.ingredient), contains(riz));
    });
  });

  group('Choisir l’accompagnement', () {
    test('un plat copieux reste seul', () async {
      final d = await preparer();
      final curry = d.depot.recette('r-curry'); // 780 kcal
      expect(choisirAccompagnement(curry, TypeRepas.dejeuner, 2000, d.depot.recettes), isNull);
    });

    test('un poisson grillé léger reçoit un féculent', () async {
      final d = await preparer();
      final dorade = d.depot.recette('r-dorade'); // 580 kcal, sans féculent
      final choix = choisirAccompagnement(dorade, TypeRepas.dejeuner, 2400, d.depot.recettes);
      expect(choix?.id, 'r-riz-oignons');
    });

    test('un plat qui a déjà son féculent reçoit des légumes ou une salade', () async {
      final d = await preparer();
      final pates = d.depot.recette('r-penne-tomate'); // 650 kcal, pâtes
      final choix = choisirAccompagnement(pates, TypeRepas.dejeuner, 2400, d.depot.recettes);
      expect(choix?.role, RoleRecette.entree);
    });

    test('pas d’accompagnement qui ferait dépasser la cible plus que le plat seul n’en manque', () async {
      final d = await preparer();
      final ojja = d.depot.recette('r-ojja'); // 640 kcal ; cible du déjeuner pour 2085 kcal : 834
      // Il manque 194 kcal ; les accompagnements de la base en font plus de 600 : le plat reste seul.
      expect(choisirAccompagnement(ojja, TypeRepas.dejeuner, 2085, d.depot.recettes), isNull);
    });

    test('jamais d’accompagnement au petit-déjeuner, jamais un plat comme accompagnement', () async {
      final d = await preparer();
      final porridge = d.depot.recette('r-porridge');
      expect(choisirAccompagnement(porridge, TypeRepas.petitDejeuner, 4000, d.depot.recettes), isNull);
      final dorade = d.depot.recette('r-dorade');
      final choix = choisirAccompagnement(dorade, TypeRepas.diner, 4000, d.depot.recettes);
      expect(choix!.estPlatPrincipal, isFalse);
    });
  });

  group('Semaine générée', () {
    test('chaque déjeuner et chaque dîner a un vrai plat', () async {
      final d = await preparer();
      final u = await inscrireYasmine(d);
      final p = await d.planning.genererSemaine(u);
      for (final r in p.repas.where((r) => r.type != TypeRepas.petitDejeuner)) {
        expect(r.recette.estPlatPrincipal, isTrue, reason: '${r.type.name} : ${r.recette.titre}');
      }
    });

    test('retirer les salades du dîner ne fait pas répéter un plat plus de deux fois', () async {
      final d = await preparer();
      final u = await inscrireYasmine(d);
      final p = await d.planning.genererSemaine(u);
      final fois = <String, int>{};
      for (final r in p.repas.where((r) => r.type != TypeRepas.petitDejeuner)) {
        fois[r.recette.titre] = (fois[r.recette.titre] ?? 0) + 1;
      }
      expect(fois.values.every((n) => n <= 2), isTrue, reason: '$fois');
    });

    test('l’accompagnement ajouté respecte les allergies et les aliments exclus', () async {
      final d = await preparer();
      final u = await inscrireYasmine(d); // allergie arachides, exclut l’aubergine
      final p = await d.planning.genererSemaine(u);
      for (final r in p.repas) {
        final a = r.accompagnement;
        if (a == null) continue;
        expect(await d.planning.raisonDuRefus(a, u.profil!), isNull, reason: a.titre);
        expect(a.id, isNot('r-mechouia'));
      }
    });

    test('un plat léger de la semaine reçoit un accompagnement, un plat copieux non', () async {
      final d = await preparer();
      final u = await inscrireYasmine(d);
      final p = await d.planning.genererSemaine(u);
      final cible = (u.profil!.besoinKcal * partDuRepas[TypeRepas.dejeuner]!).round();
      for (final r in p.repas.where((r) => r.type == TypeRepas.dejeuner)) {
        if (r.recette.kcalParPortion >= cible * .8) expect(r.accompagnement, isNull, reason: r.recette.titre);
      }
    });

    test('remplacer le plat recalcule l’accompagnement', () async {
      final d = await preparer();
      final u = await inscrireYasmine(d);
      final p = await d.planning.genererSemaine(u);
      final repas = p.repas.firstWhere((r) => r.type == TypeRepas.diner);
      await d.planning.remplacer(repas, d.depot.recette('r-curry'));
      expect(repas.recette.id, 'r-curry');
      expect(repas.accompagnement, isNull, reason: 'le curry au riz est un repas complet');
    });
  });
}
