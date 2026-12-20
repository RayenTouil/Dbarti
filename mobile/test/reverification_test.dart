import 'package:dbarti/externes/identite.dart';
import 'package:dbarti/modeles/enumerations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aide.dart';

void main() {
  group('Profil modifié après la génération : la semaine est revérifiée', () {
    test('allergie au gluten ajoutée : aucun plat avec gluten ne reste', () async {
      final d = await preparer(semaineFixe: true);
      final u = await inscrireYasmine(d);
      await d.planning.genererSemaine(u);
      expect(d.planning.planning!.repas.any((r) => r.recette.contientAllergene([Allergene.gluten])), isTrue);

      d.profil.demarrer();
      d.profil.enregistrerEtape(3, {'allergies': [Allergene.arachides, Allergene.gluten]});
      await d.profil.finaliserProfil(u);

      final repas = d.planning.planning!.repas;
      expect(repas, hasLength(21));
      expect(repas.where((r) => r.recette.contientAllergene(u.profil!.allergies)), isEmpty);
      expect(d.planning.platsRemplaces, greaterThan(0));
    });

    test('la liste de courses ne garde ni lait ni yaourt après une allergie au lactose', () async {
      final d = await preparer(semaineFixe: true);
      final u = await inscrireYasmine(d);
      await d.courses.genererListe(await d.planning.genererSemaine(u));
      expect(d.courses.liste!.articles.map((a) => a.ingredient.id), containsAll(['lait', 'yaourt']));

      d.profil.demarrer();
      d.profil.enregistrerEtape(3, {'allergies': [Allergene.lactose]});
      await d.profil.finaliserProfil(u);

      final ids = d.courses.liste!.articles.map((a) => a.ingredient.id);
      expect(ids, isNot(contains('lait')));
      expect(ids, isNot(contains('yaourt')));
    });

    test('foyer de 1 à 4 : toutes les portions et le prix suivent', () async {
      final d = await preparer();
      final u = await inscrireYasmine(d);
      await d.courses.genererListe(await d.planning.genererSemaine(u));
      final avant = d.courses.liste!.totalDT;

      d.profil.demarrer();
      d.profil.enregistrerEtape(5, {'nbPersonnes': 4});
      await d.profil.finaliserProfil(u);

      expect(d.planning.planning!.repas.map((r) => r.portions).toSet(), {4});
      expect(d.courses.liste!.totalDT, greaterThan(avant));
      expect(d.planning.platsRemplaces, 0);
    });

    test('changement sans effet : mêmes 21 plats', () async {
      final d = await preparer();
      final u = await inscrireYasmine(d);
      final avant = [for (final r in (await d.planning.genererSemaine(u)).repas) r.recette.id];
      d.profil.demarrer();
      d.profil.enregistrerEtape(2, {'objectif': Objectif.priseDeMuscle});
      await d.profil.finaliserProfil(u);
      expect([for (final r in d.planning.planning!.repas) r.recette.id], avant);
      expect(d.planning.planning!.cibleKcalJour, u.profil!.besoinKcal);
    });

    test('aucune recette possible : la semaine dangereuse est retirée, avec un message', () async {
      final d = await preparer();
      final u = await inscrireYasmine(d);
      await d.courses.genererListe(await d.planning.genererSemaine(u));
      d.profil.demarrer();
      d.profil.enregistrerEtape(3, {'regime': Regime.vegane, 'allergies': [Allergene.gluten]});
      await d.profil.finaliserProfil(u);
      expect(d.planning.planning, isNull);
      expect(d.courses.liste, isNull);
      expect(d.planning.erreur, contains('Aucune recette compatible'));
    });

    test('au démarrage, une semaine enregistrée qui n’est plus sûre est corrigée', () async {
      final identite = IdentiteMemoire();
      final d = await preparer(identite: identite);
      final u = await inscrireYasmine(d);
      await d.planning.genererSemaine(u);
      u.profil!.allergies = [Allergene.gluten]; // comme un planning enregistré par l'ancienne version
      await d.auth.enregistrer(u);

      final d2 = await preparer(base: d.base, identite: identite);
      final repas = d2.planning.planning!.repas;
      expect(repas.where((r) => r.recette.contientAllergene([Allergene.gluten])), isEmpty);
    });
  });

  test('double appui : une seule semaine est créée', () async {
    final d = await preparer();
    final u = await inscrireYasmine(d);
    await Future.wait([d.planning.genererSemaine(u), d.planning.genererSemaine(u)]);
    expect(u.plannings, hasLength(1));
  });
}
