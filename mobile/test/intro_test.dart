import 'package:dbarti/ecrans/ecran_00_intro.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aide.dart';
import 'enveloppe.dart';

void main() {
  void telephone(WidgetTester t) {
    t.view
      ..physicalSize = const Size(1080, 2340)
      ..devicePixelRatio = 3;
    addTearDown(t.view.reset);
  }

  testWidgets('six pages dans l’ordre, puis « Commencer » mène à la bienvenue', (t) async {
    telephone(t);
    final d = (await t.runAsync(preparer))!;
    var vue = false;
    await t.pumpWidget(enveloppe(d, EcranIntro(fini: () async => vue = true)));
    await t.pumpAndSettle();
    const titres = [
      'Bienvenue chez Dbarti',
      'Dis-nous qui mange à ta table',
      'On compose ta semaine',
      'Sans risque pour tes allergies',
      'Cuisine pas à pas',
      'Ta liste de courses en dinars',
    ];
    for (final (i, titre) in titres.indexed) {
      expect(find.text(titre), findsOneWidget, reason: 'page ${i + 1}');
      expect(find.text(i == 5 ? 'Commencer' : 'Suivant'), findsOneWidget);
      await t.tap(find.byKey(const Key('intro-suivant')));
      await t.pumpAndSettle();
    }
    expect(vue, isTrue);
    expect(find.text('Créer un compte'), findsOneWidget);
  });

  testWidgets('« Réduire les animations » et texte à 200 % : tout s’affiche sans déborder', (t) async {
    telephone(t);
    final d = (await t.runAsync(preparer))!;
    await t.pumpWidget(MediaQuery(
      data: const MediaQueryData(size: Size(360, 780), disableAnimations: true, textScaler: TextScaler.linear(2)),
      child: enveloppe(d, EcranIntro(fini: () async {})),
    ));
    await t.pump();
    for (var i = 0; i < 6; i++) {
      expect(t.takeException(), isNull, reason: 'page ${i + 1}');
      if (i < 5) {
        await t.tap(find.byKey(const Key('intro-suivant')));
        await t.pumpAndSettle();
      }
    }
  });
}
