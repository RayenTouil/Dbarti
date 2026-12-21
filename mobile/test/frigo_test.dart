import 'package:dbarti/ecrans/coquille_onglets.dart';
import 'package:dbarti/externes/agent_ia_gemini.dart';
import 'package:dbarti/modeles/frigo.dart';
import 'package:dbarti/outils/horloge.dart';
import 'package:dbarti/services/nutritionniste.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aide.dart';
import 'enveloppe.dart';

void main() {
  group('Mon frigo et les courses', () {
    test('cocher un article range le paquet acheté dans le frigo ; décocher l’en retire', () async {
      final d = await preparer(semaineFixe: true);
      final liste = await d.courses.genererListe(await d.planning.genererSemaine(await inscrireYasmine(d)));
      final dattes = liste.articles.firstWhere((a) => a.ingredient.id == 'datte');
      await d.courses.marquerArticle(dattes);
      final lot = d.frigo.frigo.articles.single;
      expect(lot.ingredient.id, 'datte');
      // Ce qu'on rapporte : des paquets entiers, au moins ce que la semaine demande.
      expect(lot.quantite, greaterThanOrEqualTo(dattes.quantite));
      expect(lot.quantite, liste.quantiteAchetee(dattes));
      expect(lot.rangement, Rangement.frigo);
      expect(dattes.dejaALaMaison, isTrue);
      expect(dattes.prixCompte, 0);
      await d.courses.marquerArticle(dattes);
      expect(d.frigo.frigo.estVide, isTrue);
      expect(dattes.dejaALaMaison, isFalse);
    });

    test('un poisson prévu dimanche va directement au congélateur', () async {
      final d = await preparer(semaineFixe: true);
      final liste = await d.courses.genererListe(await d.planning.genererSemaine(await inscrireYasmine(d)));
      await d.courses.marquerArticle(liste.articles.firstWhere((a) => a.ingredient.id == 'dorade'));
      final dorade = d.frigo.frigo.articles.single;
      expect(dorade.rangement, Rangement.congelateur);
      // Le frigo le couvre jusqu'à dimanche : il n'est plus à acheter.
      final nouvelle = await d.courses.genererListe(d.planning.planning!);
      expect(nouvelle.articles.firstWhere((a) => a.ingredient.id == 'dorade').dejaALaMaison, isTrue);
    });

    test('ce qui attend dans le frigo n’est plus acheté : il ne reste que le manque', () async {
      final d = await preparer(semaineFixe: true);
      final planning = await d.planning.genererSemaine(await inscrireYasmine(d));
      final avant = (await d.courses.genererListe(planning)).articles.firstWhere((a) => a.ingredient.id == 'tomate');
      expect(avant.nbConditionnements, 2); // 1 130 g → 2 sachets de 1 kg
      final prixAvant = avant.prixDT;
      await d.frigo.ajouter(d.depot.ingredient('tomate'), 500, 'g');
      final liste = d.courses.liste!;
      final tomate = liste.articles.firstWhere((a) => a.ingredient.id == 'tomate');
      expect(tomate.enStock, 500);
      expect(tomate.aAcheter, closeTo(630, 1e-9));
      expect(tomate.nbConditionnements, 1);
      expect(tomate.prixDT, closeTo(prixAvant / 2, 1e-9));
      expect(liste.totalDT, closeTo(85.400 - prixAvant / 2, 1e-9));
    });

    test('un lot ne sert qu’avant sa date', () async {
      final d = await preparer(semaineFixe: true);
      final planning = await d.planning.genererSemaine(await inscrireYasmine(d));
      await d.courses.genererListe(planning);
      // Du poulet à finir aujourd'hui (mardi) : il couvre le wrap de mardi, pas le poulet sauté de mercredi.
      await d.frigo.ajouter(d.depot.ingredient('poulet'), 1000, 'g', limite: jourSeul(maintenant()), limiteChoisie: true);
      final poulet = d.courses.liste!.articles.firstWhere((a) => a.ingredient.id == 'poulet');
      expect(poulet.enStock, greaterThan(0));
      expect(poulet.aAcheter, greaterThan(0));
      expect(poulet.enStock, lessThan(poulet.quantite));
    });

    test('« J’ai tout acheté » range toute la liste ; elle est alors couverte', () async {
      final d = await preparer(semaineFixe: true);
      final liste = await d.courses.genererListe(await d.planning.genererSemaine(await inscrireYasmine(d)));
      final n = await d.courses.toutRanger();
      expect(n, liste.articles.length);
      expect(d.courses.liste!.totalDT, 0);
    });
  });

  group('Mon frigo et la cuisine', () {
    test('cuisiner sort les ingrédients du frigo et compte ce qui a été cuisiné', () async {
      final d = await preparer(semaineFixe: true);
      await inscrireYasmine(d);
      final omelette = d.depot.recette('r-omelette');
      for (final l in omelette.lignes) {
        await d.frigo.ajouter(l.ingredient, l.quantite * 2, l.unite);
      }
      final pris = await d.frigo.cuisiner(omelette.lignes);
      expect(pris, omelette.lignes.map((l) => l.ingredient).toSet().length);
      for (final l in omelette.lignes) {
        expect(d.frigo.grammesDe(l.ingredient), closeTo(l.ingredient.grammes(l.quantite, l.unite), 1e-6));
      }
      expect(d.frigo.frigo.cuisineCeMois(maintenant()), greaterThan(0));
    });

    test('un repas cuisiné n’est plus sur la liste de courses, et le reste après relecture', () async {
      final d = await preparer(semaineFixe: true);
      final u = await inscrireYasmine(d);
      final planning = await d.planning.genererSemaine(u);
      double tomates() => d.courses.liste!.articles.firstWhere((a) => a.ingredient.id == 'tomate').quantite;
      await d.courses.genererListe(planning);
      final avant = tomates();
      final ojja = planning.repas.firstWhere((r) => r.recette.id == 'r-ojja');
      await d.planning.marquerCuisine(ojja);
      expect(tomates(), lessThan(avant));
      d.auth.seDeconnecter();
      await d.auth.connecter('yasmine@exemple.tn', 'soleil2024');
      expect(d.auth.utilisateurCourant!.planningCourant!.repas.where((r) => r.cuisine), hasLength(1));
    });

    test('jeter compte dans le bilan du mois ; le frigo suit le compte', () async {
      final d = await preparer(semaineFixe: true);
      await inscrireYasmine(d);
      final a = await d.frigo.ajouter(d.depot.ingredient('yaourt'), 4, 'pot');
      await d.frigo.ajouter(d.depot.ingredient('lait'), 1000, 'ml');
      await d.frigo.retirer(a, jete: true);
      expect(d.frigo.frigo.jeteCeMois(maintenant()), greaterThan(0));
      d.auth.seDeconnecter();
      expect(d.frigo.frigo.estVide, isTrue);
      await d.auth.connecter('yasmine@exemple.tn', 'soleil2024');
      await d.frigo.pret;
      expect(d.frigo.frigo.articles.single.ingredient.id, 'lait');
      expect(d.frigo.frigo.jeteCeMois(maintenant()), greaterThan(0));
    });

    test('dates de conservation : poisson 1 jour, œufs 3 semaines, riz sans date, congélateur 3 mois', () async {
      final d = await preparer();
      final jour = jourSeul(maintenant());
      DateTime? limite(String id, [Rangement? r]) {
        final i = d.depot.ingredient(id);
        return Frigo.limitePour(i, r ?? Rangement.pour(i), maintenant());
      }

      expect(limite('dorade'), jour.add(const Duration(days: 1)));
      expect(limite('oeuf'), jour.add(const Duration(days: 21)));
      expect(limite('riz'), isNull);
      expect(Rangement.pour(d.depot.ingredient('riz')), Rangement.placard);
      expect(Rangement.pour(d.depot.ingredient('oignon')), Rangement.placard);
      expect(limite('poulet', Rangement.congelateur), jour.add(const Duration(days: 90)));
    });
  });

  group('Mon frigo et le planning', () {
    test('le nutritionniste cuisine le poulet à finir avant sa date', () async {
      final d = await preparer();
      final u = await inscrireYasmine(d);
      final p = u.profil!;
      final sures = await d.planning.recettesSures(p);
      final poulet = d.depot.ingredient('poulet');
      for (final graine in [1, 2, 3]) {
        final n = Nutritionniste(
          p,
          sures,
          servie: (r, t) => d.depot.typesDe(r).contains(t),
          catalogue: p.enseigne?.catalogue,
          graine: graine,
          reserve: [Reserve(poulet, 300, jourLimite: 2)],
        );
        final semaine = n.composer();
        final avantMercredi = semaine.take(9).where((m) => [m.plat, ?m.complement].any((r) => r.lignes.any((l) => l.ingredient == poulet)));
        expect(avantMercredi, isNotEmpty, reason: 'graine $graine');
      }
    });

    test('Gemini reçoit ce qui doit être fini, avec son dernier jour', () async {
      final d = await preparer();
      final u = await inscrireYasmine(d);
      final agent = AgentIAGemini(d.depot, (_, _) async => null);
      final n = agent.nutritionniste(u.profil!, 0, const [], reserve: [Reserve(d.depot.ingredient('poulet'), 600, jourLimite: 2)]);
      final consigne = agent.consigne(u.profil!, n, 0);
      expect(consigne, contains('Blanc de poulet (600 g, au plus tard mercredi)'));
    });
  });

  testWidgets('ajouter un aliment depuis l’onglet Frigo', (t) async {
    final d = (await t.runAsync(() async {
      final d = await familleAvecSemaine();
      await d.frigo.pret; // le frigo du compte est relu (vrai disque)
      return d;
    }))!;
    await t.pumpWidget(enveloppe(d, const CoquilleOnglets(ongletInitial: Onglet.frigo)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ajouter-aliment')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('chercher-aliment')), 'poul');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('aliment-poulet')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('quantite-plus')));
    await t.pumpAndSettle();
    expect(find.text('550 g'), findsOneWidget);
    await t.tap(find.byKey(const Key('enregistrer-aliment')));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100))); // l'écriture sur le disque
    await t.pumpAndSettle();
    // Du poulet à finir après-demain : il est « à finir vite », et rangé au frigo plus bas.
    expect(find.byKey(const Key('vite-poulet')), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('frigo-poulet-frigo')), 200, scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const Key('frigo-poulet-frigo')), findsOneWidget);
    expect(d.frigo.frigo.articles.single.quantite, 550);
  });
}
