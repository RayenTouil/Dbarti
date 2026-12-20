import 'package:dbarti/donnees/depot_donnees.dart';
import 'package:dbarti/modeles/enumerations.dart';
import 'package:dbarti/modeles/ingredient.dart';
import 'package:dbarti/modeles/liste_courses.dart';
import 'package:dbarti/modeles/planning_semaine.dart';
import 'package:dbarti/modeles/profil_nutritionnel.dart';
import 'package:dbarti/modeles/recette.dart';
import 'package:dbarti/modeles/repas.dart';
import 'package:dbarti/services/nutritionniste.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aide.dart';

/// Une base variée : 12 matins, 48 plats (la moitié tunisiens) et 8 compléments.
List<Recette> _base(DepotDonnees d) {
  const proteines = [('poulet', 180), ('thon', 130), ('oeuf', 160), ('pois-chiche', 250), ('dorade', 200), ('lentilles', 90)];
  const feculents = [('riz', 80), ('penne', 80), ('tortilla', 90), ('pain-complet', 100)];
  const legumes = ['tomate', 'carotte', 'poivron', 'concombre'];
  Recette r(String id, RoleRecette role, String pays, int minutes, Map<String, int> grammes) {
    final kcal = grammes.entries.fold(0.0, (s, e) => s + d.ingredient(e.key).kcalPour100g * e.value / 100).round();
    return Recette.depuisJson({
      'id': id, 'titre': id, 'role': role.name, 'photoUrl': '', 'tempsPreparationMin': minutes, 'portions': 1, 'kcalParPortion': kcal, //
      'regimesCompatibles': <String>[], 'cuisine': 'Orientale', 'pays': pays, 'equipements': <String>[], 'etapes': [{'ordre': 1, 'instruction': 'Cuire.'}],
      'lignes': [for (final e in grammes.entries) {'ingredient': e.key, 'quantite': e.value, 'unite': 'g'}],
    }, d);
  }

  return [
    for (var i = 0; i < 12; i++)
      r('matin-$i', RoleRecette.petitDejeuner, i.isEven ? 'Tunisie' : 'France', 10,
          {['avoine', 'pain-complet', 'oeuf'][i % 3]: 90, ['lait', 'yaourt', 'orange', 'banane'][i % 4]: 200}),
    for (var i = 0; i < 48; i++)
      r('plat-$i', RoleRecette.plat, i.isEven ? 'Tunisie' : ['Italie', 'Inde', 'Mexique'][i % 3], 20 + i % 5 * 5, {
        proteines[i % 6].$1: proteines[i % 6].$2,
        feculents[(i ~/ 6) % 4].$1: feculents[(i ~/ 6) % 4].$2,
        legumes[i % 4]: 120 + i,
      }),
    for (var i = 0; i < 8; i++)
      r('salade-$i', RoleRecette.entree, i.isEven ? 'Tunisie' : 'Italie', 10, {legumes[i % 4]: 200, 'pois-chiche': 20 + 10 * i}),
  ];
}

Nutritionniste _nutritionniste(DepotDonnees d, ProfilNutritionnel p, {int graine = 1, List<Set<Recette>> historique = const [], List<Recette>? base}) =>
    Nutritionniste(p, base ?? _base(d),
        servie: (r, t) => (r.role == RoleRecette.petitDejeuner) == (t == TypeRepas.petitDejeuner), graine: graine, historique: historique);

ProfilNutritionnel _profil(Objectif o) => ProfilNutritionnel()
  ..age = 22
  ..sexe = Sexe.homme
  ..tailleCm = 180
  ..poidsKg = 78
  ..activite = NiveauActivite.moderementActif
  ..objectif = o
  ..calculerBesoin()
  ..calculerMacros();

double _kcal(Menu m) => (m.plat.kcalParPortion + (m.complement?.kcalParPortion ?? 0)) * m.part;
double _proteines(Menu m) => (m.plat.nutriments.proteines + (m.complement?.nutriments.proteines ?? 0)) * m.part;

void main() {
  late DepotDonnees d;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    d = await DepotDonnees.charger();
  });

  group('La semaine d’un nutritionniste', () {
    test('chaque jour : les calories de l’objectif, à 12 % près', () {
      for (final o in Objectif.values) {
        final p = _profil(o);
        final s = _nutritionniste(d, p).composer();
        expect(s, hasLength(21));
        for (var j = 0; j < 7; j++) {
          final kcal = s.sublist(3 * j, 3 * j + 3).fold(0.0, (t, m) => t + _kcal(m));
          expect(kcal, closeTo(p.besoinKcal, p.besoinKcal * .12), reason: '${o.name}, jour $j');
        }
      }
    });

    test('prendre du muscle : 1,8 g de protéines par kg, tenu tous les jours', () {
      final p = _profil(Objectif.priseDeMuscle);
      expect(p.proteinesG, 140); // 78 kg × 1,8
      final s = _nutritionniste(d, p).composer();
      for (var j = 0; j < 7; j++) {
        expect(s.sublist(3 * j, 3 * j + 3).fold(0.0, (t, m) => t + _proteines(m)), greaterThan(140 * .9), reason: 'jour $j');
      }
    });

    test('au moins 60 % des repas du pays choisi ; la part se règle', () {
      final p = _profil(Objectif.equilibre);
      int duPays() => _nutritionniste(d, p).composer().where((m) => m.plat.pays == 'Tunisie').length;
      expect(duPays() / 21, greaterThanOrEqualTo(.6));
      p.partPays = 90;
      expect(duPays() / 21, greaterThanOrEqualTo(.9));
    });

    test('aucun plat principal deux fois, et pas la même forme de repas tous les midis', () {
      for (var g = 0; g < 5; g++) {
        final s = _nutritionniste(d, _profil(Objectif.equilibre), graine: g).composer();
        final plats = [for (var i = 0; i < 21; i++) if (i % 3 != 0) s[i].plat.id];
        expect(plats.toSet(), hasLength(14));
        for (var i = 0; i < 21; i += 3) {
          expect(s[i].complement, isNull, reason: 'petit-déjeuner');
        }
        final avec = [for (var i = 0; i < 21; i++) if (i % 3 != 0) s[i].complement != null];
        expect(avec.toSet(), isNot({true}), reason: 'un plat complet reste seul');
      }
    });

    test('deux semaines de suite sont différentes', () {
      final p = _profil(Objectif.equilibre);
      final a = {for (final m in _nutritionniste(d, p).composer()) m.plat};
      final b = {for (final m in _nutritionniste(d, p, graine: 2, historique: [a]).composer()) m.plat};
      expect(b.where((r) => r.estPlatPrincipal && a.contains(r)).length, lessThanOrEqualTo(3));
    });

    test('les goûts comptent : un plat aimé revient, un plat écarté attend', () {
      final p = _profil(Objectif.equilibre)
        ..noterGout('plat-2', 1)
        ..noterGout('plat-4', -1);
      var aime = 0, ecarte = 0;
      for (var g = 0; g < 8; g++) {
        final ids = {for (final m in _nutritionniste(d, p, graine: g).composer()) m.plat.id};
        if (ids.contains('plat-2')) aime++;
        if (ids.contains('plat-4')) ecarte++;
      }
      expect(aime, greaterThan(ecarte));
    });

    test('porc et alcool : jamais mis d’office dans la semaine', () {
      final porc = {'id': 'jambon-cru', 'nom': 'Jambon', 'rayon': 'Boucherie', 'kcalPour100g': 200};
      final base = _base(d);
      final interdits = {for (final r in base.take(60).where((r) => r.estPlatPrincipal).take(20)) r.id};
      final avecPorc = [
        for (final r in base)
          interdits.contains(r.id) ? Recette.depuisJson({...r.versJson(), 'lignes': [{'ingredient': 'porc', 'quantite': 100, 'unite': 'g'}]}, _AvecPorc(d, porc)) : r,
      ];
      final s = _nutritionniste(d, _profil(Objectif.equilibre), base: avecPorc).composer();
      expect(s.where((m) => interdits.contains(m.plat.id)), isEmpty);
    });

    test('la proposition de l’IA est gardée quand elle est bonne, corrigée quand elle se répète', () {
      final p = _profil(Objectif.equilibre);
      final bonne = _nutritionniste(d, p, graine: 5).composer();
      final gardee = _nutritionniste(d, p).composer(souhaites: bonne);
      expect([for (var i = 0; i < 21; i++) if (gardee[i].plat == bonne[i].plat) i].length, greaterThanOrEqualTo(15));
      final repetee = [for (var i = 0; i < 21; i++) bonne[i % 3]];
      final corrigee = _nutritionniste(d, p).composer(souhaites: repetee);
      expect({for (var i = 0; i < 21; i++) if (i % 3 != 0) corrigee[i].plat}, hasLength(greaterThan(10)));
    });

    test('aucun plat possible : l’erreur nomme le repas', () {
      expect(() => _nutritionniste(d, _profil(Objectif.equilibre), base: const []).composer(),
          throwsA(isA<AucunPlat>().having((e) => e.type, 'type', TypeRepas.petitDejeuner)));
    });
  });

  group('Le repas', () {
    Repas repas({double part = 1}) => Repas(
        jour: aujourdhuiDesTests, type: TypeRepas.diner, portions: 2, recette: d.recette('r-dorade'), accompagnement: d.recette('r-riz-oignons'), part: part);

    test('une grande assiette compte dans les calories, les protéines et les courses', () {
      expect(repas().kcal, 580 + 660);
      expect(repas(part: 1.5).kcal, (1240 * 1.5).round());
      expect(repas(part: 1.5).nutriments.proteines, closeTo(repas().nutriments.proteines * 1.5, 1e-9));
      expect(repas(part: 1.5).assiette, 'grande assiette (×1,5)');
      expect(repas().assiette, isNull);
      double poisson(double part) {
        final semaine = PlanningSemaine(dateDebut: aujourdhuiDesTests, cibleKcalJour: 2000, repas: [
          for (var i = 0; i < 21; i++)
            Repas(jour: aujourdhuiDesTests, type: TypeRepas.values[i % 3], portions: 1, recette: d.recette('r-dorade'), part: part),
        ]);
        final liste = ListeCourses(catalogue: d.enseigne('carrefour').catalogue)..generer(semaine);
        return liste.articles.firstWhere((a) => a.ingredient.id == 'dorade').quantite;
      }
      expect(poisson(1.5), closeTo(poisson(1) * 1.5, 1e-6));
    });

    test('le complément et la taille sont enregistrés ; un ancien repas sans eux se relit', () {
      final relu = Repas.depuisJson(repas(part: 1.25).versJson(), d);
      expect(relu.accompagnement?.id, 'r-riz-oignons');
      expect(relu.part, 1.25);
      final ancien = Repas.depuisJson(repas().versJson()..remove('accompagnement')..remove('part'), d);
      expect(ancien.accompagnement, isNull);
      expect(ancien.part, 1);
    });

    test('changer le plat oublie le complément et la taille de l’ancien', () {
      final r = repas(part: 1.5)..changerRecette(d.recette('r-curry'));
      expect(r.accompagnement, isNull);
      expect(r.kcal, d.recette('r-curry').kcalParPortion);
    });
  });

  group('Dans l’application', () {
    test('chaque déjeuner et dîner a un vrai plat ; rien d’interdit, même en complément', () async {
      final a = await preparer();
      final u = await inscrireYasmine(a);
      final p = await a.planning.genererSemaine(u);
      for (final r in p.repas) {
        if (r.type != TypeRepas.petitDejeuner) expect(r.recette.estPlatPrincipal, isTrue, reason: r.recette.titre);
        for (final x in r.recettes) {
          expect(await a.planning.raisonDuRefus(x, u.profil!), isNull, reason: x.titre);
        }
      }
    });

    test('remplacer un plat apprend le goût ; le cœur se garde après une reconnexion', () async {
      final a = await preparer();
      final u = await inscrireYasmine(a);
      final p = await a.planning.genererSemaine(u);
      final r = p.repas.last, ecarte = r.recette.id;
      final choix = (await a.planning.proposerRemplacements(r)).first;
      await a.planning.remplacer(r, choix);
      expect(u.profil!.gouts[ecarte], -1);
      await a.planning.aimer(choix, aimee: true);
      expect(ProfilNutritionnel.depuisJson(u.profil!.versJson(), a.depot).gouts[choix.id], 1);
      await a.planning.aimer(choix, aimee: false);
      expect(u.profil!.gouts.containsKey(choix.id), isFalse);
    });
  });
}

/// Le dépôt de test, avec un ingrédient « porc » en plus.
class _AvecPorc extends Fake implements DepotDonnees {
  _AvecPorc(this._depot, this._json);
  final DepotDonnees _depot;
  final Map<String, dynamic> _json;

  @override
  Ingredient ingredient(String id) => id == 'porc' ? Ingredient.depuisJson({..._json, 'id': 'porc'}) : _depot.ingredient(id);
}
