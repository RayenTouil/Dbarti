// Aucun débordement sur un petit téléphone (320 dp), avec un texte à 200 %,
// et des cibles d'au moins 48 dp. Un débordement fait échouer un test de widget.
import 'package:dbarti/demarrage.dart';
import 'package:dbarti/ecrans/coquille_onglets.dart';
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
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'enveloppe.dart';

Widget _etape(Dependances d, int n) {
  d.profil.demarrer();
  return EcranQuestionnaire(etapeAModifier: n);
}

final _ecrans = <String, Widget Function(Dependances)>{
  'bienvenue': (_) => const EcranBienvenue(),
  'visiteur': (_) => const CoquilleVisiteur(),
  'inscription': (_) => const EcranInscription(),
  'connexion': (_) => const EcranConnexion(),
  for (var n = 1; n <= 6; n++) 'étape $n': (d) => _etape(d, n),
  'besoin': (_) => const EcranProfilNutritionnel(),
  'génération': (_) => const EcranGeneration(),
  for (final o in Onglet.values) 'onglet ${o.name}': (_) => CoquilleOnglets(ongletInitial: o),
  'semaine': (_) => const EcranSemaine(),
  'recette': (d) => EcranRecette(recette: d.depot.recette('r-curry')),
  'recette refusée': (d) => EcranRecette(recette: d.depot.recette('r-nouilles-cacahuete')),
  'cuisine': (d) => EcranModeCuisine(recette: d.depot.recette('r-curry')),
  'achat': (_) => const EcranAchat(),
};

void main() {
  for (final MapEntry(key: nom, value: ecran) in _ecrans.entries) {
    for (final (largeur, echelle) in [(320.0, 1.0), (320.0, 2.0), (360.0, 1.3), (412.0, 1.0)]) {
      testWidgets('$nom, $largeur dp, texte × $echelle', (t) async {
        t.view
          ..physicalSize = Size(largeur, 720)
          ..devicePixelRatio = 1;
        t.platformDispatcher.textScaleFactorTestValue = echelle;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final d = (await t.runAsync(familleAvecSemaine))!;
        await t.pumpWidget(enveloppe(d, ecran(d)));
        await t.pumpAndSettle(const Duration(milliseconds: 120));
        expect(t.takeException(), isNull);
        final liste = find.byType(Scrollable).first;
        await t.drag(liste, const Offset(0, -3000), warnIfMissed: false);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('$nom : cibles de 48 dp et noms pour le lecteur d’écran', (t) async {
      final poignee = t.ensureSemantics();
      t.view
        ..physicalSize = const Size(360, 800)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final d = (await t.runAsync(familleAvecSemaine))!;
      await t.pumpWidget(enveloppe(d, ecran(d)));
      await t.pumpAndSettle(const Duration(milliseconds: 120));
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      poignee.dispose();
    });
  }
}
