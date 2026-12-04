import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Charge les vraies polices (Bagel Fat One, Rubik, icônes Lucide) avant les tests :
/// la mise en page testée est celle du téléphone, pas celle de la police de test.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final nom in ['BagelFatOne', 'Rubik']) {
    await (FontLoader(nom)..addFont(rootBundle.load('assets/polices/$nom.ttf'))).load();
  }
  await (FontLoader('packages/lucide_icons_flutter/Lucide')
        ..addFont(rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf')))
      .load();
  await testMain();
}
