// Rend le logo en PNG avec les vraies polices : icône de l'application et image du README.
// Ignoré par défaut. Pour régénérer, puis refaire les icônes Android :
//   flutter test --dart-define=LOGO=true --update-goldens test/logo_test.dart
//   dart run flutter_launcher_icons
import 'package:dbarti/composants/logo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _actif = bool.fromEnvironment('LOGO');

void main() {
  void rendre(String fichier, Widget logo) => testWidgets(fichier, (t) async {
        t.view
          ..physicalSize = const Size(1024, 1024)
          ..devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: RepaintBoundary(child: logo)));
        await expectLater(find.byType(RepaintBoundary).first, matchesGoldenFile(fichier));
      }, skip: !_actif);

  rendre('../assets/icone/icone.png', const LogoDbarti(taille: 1024));
  // Icône adaptative : flutter_launcher_icons ajoute une marge de 16 % de chaque côté, et Android
  // découpe un cercle dans les 66 % du centre : 0,88 × 0,68 ≈ 0,6, l'assiette reste entière.
  rendre('../assets/icone/icone_premier_plan.png', const LogoDbarti(taille: 1024, fond: false, part: .88));
  rendre('../../docs/logo/logo.png', const LogoDbarti(taille: 1024));
}
