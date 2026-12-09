// Captures d'écran dessinées par Flutter avec les vraies polices (360 × 800 dp).
// Ignoré par défaut. Pour régénérer les images de docs/captures :
//   flutter test --dart-define=CAPTURES=true --update-goldens test/captures_test.dart
import 'package:dbarti/demarrage.dart';
import 'package:dbarti/ecrans/coquille_onglets.dart';
import 'package:dbarti/ecrans/ecran_00_intro.dart';
import 'package:dbarti/ecrans/ecran_01_bienvenue.dart';
import 'package:dbarti/ecrans/ecran_02_inscription.dart';
import 'package:dbarti/ecrans/ecran_03_connexion.dart';
import 'package:dbarti/ecrans/ecran_11_profil_nutritionnel.dart';
import 'package:dbarti/ecrans/ecran_12_generation.dart';
import 'package:dbarti/ecrans/ecran_12_semaine.dart';
import 'package:dbarti/ecrans/ecran_14_recette.dart';
import 'package:dbarti/ecrans/ecran_15_mode_cuisine.dart';
import 'package:dbarti/ecrans/ecran_17_achat.dart';
import 'package:dbarti/ecrans/ecran_questionnaire.dart';
import 'package:dbarti/modeles/enumerations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'enveloppe.dart';

const _actif = bool.fromEnvironment('CAPTURES');

Future<void> _photos(WidgetTester t) async {
  await t.runAsync(() async {
    for (final image in t.widgetList<Image>(find.byType(Image, skipOffstage: false))) {
      await precacheImage(image.image, t.element(find.byType(MaterialApp)));
    }
    for (final boite in t.widgetList<Container>(find.byType(Container, skipOffstage: false))) {
      final d = boite.decoration;
      if (d is BoxDecoration && d.image != null) {
        await precacheImage(d.image!.image, t.element(find.byType(MaterialApp)));
      }
    }
  });
  await t.pumpAndSettle();
}

void main() {
  void capture(String nom, Widget Function(Dependances d) ecran, {Future<void> Function(WidgetTester t)? puis}) =>
      testWidgets(nom, (t) async {
        t.view
          ..physicalSize = const Size(720, 1600)
          ..devicePixelRatio = 2;
        addTearDown(t.view.reset);
        final d = (await t.runAsync(familleAvecSemaine))!;
        await t.pumpWidget(enveloppe(d, ecran(d)));
        await t.pumpAndSettle(const Duration(milliseconds: 120));
        await puis?.call(t);
        await t.pumpAndSettle();
        await _photos(t);
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../../docs/captures/$nom.png'));
      }, skip: !_actif);

  Widget etape(Dependances d, int n) {
    d.profil.demarrer();
    return EcranQuestionnaire(etapeAModifier: n);
  }

  EcranRecette fiche(Dependances d) =>
      EcranRecette.duRepas(d.planning.planning!.repasDe(d.planning.planning!.dateDebut, TypeRepas.dejeuner));

  Future<void> appuyer(WidgetTester t, String cle) async {
    await t.tap(find.byKey(Key(cle)));
    await t.pumpAndSettle();
  }

  for (var i = 0; i < 6; i++) {
    capture('00_intro_${i + 1}', (d) => EcranIntro(fini: () async {}), puis: (t) async {
      for (var k = 0; k < i; k++) {
        await t.tap(find.byKey(const Key('intro-suivant')));
        await t.pumpAndSettle();
      }
    });
  }
  capture('01_bienvenue', (d) => const EcranBienvenue());
  capture('01v_visiteur', (d) => const CoquilleVisiteur());
  capture('01r_compte_demande', (d) => const CoquilleVisiteur(), puis: (t) => t.tap(find.text('Courses')));
  capture('02E_inscription_erreur', (d) => const EcranInscription(), puis: (t) async {
    await t.enterText(find.byKey(const Key('champ-nom')), 'Leïla Ben Salem');
    await t.enterText(find.byKey(const Key('champ-email')), 'leila@exemple');
    await appuyer(t, 'bouton-continuer-inscription');
    FocusManager.instance.primaryFocus?.unfocus();
  });
  capture('03_connexion', (d) => const EcranConnexion());
  for (final (n, nom) in [(1, 'corps'), (2, 'objectif'), (3, 'contraintes'), (4, 'gouts'), (5, 'table'), (6, 'cuisine')]) {
    capture('0${n + 3}_$nom', (d) => etape(d, n));
  }
  capture('11_besoin', (d) => const EcranProfilNutritionnel());
  capture('12g_generation', (d) => const EcranGeneration());
  capture('12_aujourdhui', (d) => const CoquilleOnglets(),
      puis: (t) => appuyer(t, 'moment-dejeuner'));
  capture('12m_matin', (d) => const CoquilleOnglets());
  capture('12s_semaine', (d) => const EcranSemaine());
  capture('13_remplacer', (d) => const CoquilleOnglets(), puis: (t) => appuyer(t, 'remplacer'));
  capture('14_recette', fiche);
  capture('14R_recette_refusee', (d) => EcranRecette(recette: d.depot.recette('r-nouilles-cacahuete')));
  capture('15_cuisine', (d) => EcranModeCuisine(recette: d.depot.recette('r-curry')), puis: (t) async {
    await appuyer(t, 'etape-suivante');
  });
  capture('16_courses', (d) => const CoquilleOnglets(ongletInitial: Onglet.courses));
  capture('17_achat', (d) => const EcranAchat());
  capture('18_profil', (d) => const CoquilleOnglets(ongletInitial: Onglet.profil));
  capture('19_recettes', (d) => const CoquilleOnglets(ongletInitial: Onglet.recettes));
}
