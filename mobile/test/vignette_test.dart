import 'package:dbarti/composants/assiette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aide.dart';

void main() {
  Widget dans(Widget enfant, {double echelle = 1}) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: const Size(390, 844), textScaler: TextScaler.linear(echelle)),
          child: Scaffold(body: SingleChildScrollView(child: Row(children: [SizedBox(width: 110, child: enfant)]))),
        ),
      );

  testWidgets('la vignette montre le nom du plat et celui de son accompagnement', (t) async {
    final d = await t.runAsync(preparer);
    await t.pumpWidget(dans(VignettePlat(
      recette: d!.depot.recette('r-dorade'),
      accompagnement: d.depot.recette('r-riz-oignons'),
      largeur: 110,
    )));
    expect(find.text('Dorade grillée et légumes'), findsOneWidget);
    expect(find.text('+ Riz pilaf aux oignons et au cumin'), findsOneWidget);
  });

  testWidgets('texte agrandi à 200 % : le nom passe sur plusieurs lignes sans déborder', (t) async {
    final d = await t.runAsync(preparer);
    await t.pumpWidget(dans(
      VignettePlat(
        recette: d!.depot.recette('r-tartine-cacahuete'),
        accompagnement: d.depot.recette('r-riz-oignons'),
        largeur: 110,
        details: '10 min · Américaine',
      ),
      echelle: 2,
    ));
    expect(t.takeException(), isNull);
  });
}
