// Images du README dessinées par Flutter (vraies polices, vrais émaux). Ignoré par défaut.
//   flutter test --dart-define=README=true --update-goldens test/readme_test.dart
// puis docs/readme/fabriquer.sh assemble les GIF.
import 'package:dbarti/composants/assiette.dart';
import 'package:dbarti/composants/coulee.dart';
import 'package:dbarti/composants/logo.dart';
import 'package:dbarti/composants/mouvement.dart';
import 'package:dbarti/theme/couleurs.dart';
import 'package:dbarti/theme/typographie.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aide.dart';

const _actif = bool.fromEnvironment('README');

Widget _cadre(Widget enfant) => MaterialApp(
      debugShowCheckedModeBanner: false,
      home: MediaQuery(
        data: const MediaQueryData(size: Size(1280, 440)),
        child: Material(color: Couleurs.email, child: enfant),
      ),
    );

void main() {
  testWidgets('bannière animée (images)', (t) async {
    t.view
      ..physicalSize = const Size(1280, 440)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final d = (await t.runAsync(preparer))!;
    Widget plat(String id, Teinte teinte, double taille) => Plat(recette: d.depot.recette(id), teinte: teinte, taille: taille);
    await t.pumpWidget(_cadre(
      Coulee(
        teinte: Teinte.cobalt,
        gouttes: const [40, 88, 30, 64, 22, 52, 70, 26, 58, 34],
        depasse: 150,
        child: SizedBox(
          height: 400,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              const Positioned(left: 56, top: 40, child: Roule(child: AssietteDbarti(taille: 230))),
              Positioned(
                left: 330,
                top: 70,
                // Le titre blanc apparaît une fois l'émail coulé (sinon il serait illisible sur le fond clair).
                child: Entree(
                  duree: const Duration(milliseconds: 1000),
                  courbe: const Interval(.6, 1, curve: Curves.easeOutCubic),
                  construire: (v, c) => Opacity(opacity: v, child: c),
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    Text('Dbarti', textScaler: TextScaler.noScaling, style: Textes.titre(104, couleur: Colors.white)),
                    Text('Chnowa dbartek lyoum ?',
                        textScaler: TextScaler.noScaling, style: Textes.texte(32, fort: true, couleur: Colors.white)),
                  ],
                ),
                ),
              ),
              Positioned(left: 820, top: 40, child: Pose(child: plat('r-ojja', Teinte.miel, 250))),
              Positioned(left: 1030, top: 170, child: Pose(child: plat('r-curry', Teinte.vert, 200))),
              Positioned(left: 700, top: 230, child: Pose(child: plat('r-porridge', Teinte.blanc, 160))),
            ],
          ),
        ),
      ),
    ));
    await t.runAsync(() async {
      for (final image in t.widgetList<Image>(find.byType(Image))) {
        await precacheImage(image.image, t.element(find.byType(Coulee)));
      }
      for (final boite in t.widgetList<Container>(find.byType(Container))) {
        final deco = boite.decoration;
        if (deco is BoxDecoration && deco.image != null) await precacheImage(deco.image!.image, t.element(find.byType(Coulee)));
      }
    });
    for (var i = 0; i < 16; i++) {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('../../docs/readme/images/banniere_${i.toString().padLeft(2, '0')}.png'));
      await t.pump(const Duration(milliseconds: 70));
    }
  }, skip: !_actif);

  testWidgets('équipe', (t) async {
    t.view
      ..physicalSize = const Size(1280, 440)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const equipe = [
      ('Youssef Kobbi', 'YK', Teinte.miel),
      ('Yassine Affes', 'YA', Teinte.cobalt),
      ('Mohamed Amine Chakroun', 'MC', Teinte.vert),
      ('Ghada Hajjem', 'GH', Teinte.piment),
      ('Rayen Touil', 'RT', Teinte.blanc),
    ];
    await t.pumpWidget(_cadre(
      Padding(
        padding: const EdgeInsets.fromLTRB(40, 34, 40, 20),
        child: Column(
          spacing: 26,
          children: [
            Text('L’équipe Dbarti', textScaler: TextScaler.noScaling, style: Textes.titre(52)),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (nom, initiales, teinte) in equipe)
                  Expanded(
                    child: Column(
                      spacing: 14,
                      children: [
                        Assiette(
                          teinte: teinte,
                          taille: 180,
                          child: Text(initiales,
                              textScaler: TextScaler.noScaling, style: Textes.titre(56, couleur: teinte.texte)),
                        ),
                        Text(nom,
                            textAlign: TextAlign.center,
                            textScaler: TextScaler.noScaling,
                            style: Textes.texte(24, fort: true)),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../../docs/readme/equipe.png'));
  }, skip: !_actif);
}
