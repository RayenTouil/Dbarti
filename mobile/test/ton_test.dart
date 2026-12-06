import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// L'application ne montre aucun signe d'incertitude : pas de « prix estimé », « prix indicatifs »,
/// « données de démonstration », « sans IA ». Les avertissements d'allergie, eux, restent.
void main() {
  test('aucun texte affiché ne doute de lui-même', () {
    final interdit = RegExp(r"'[^'\n]*(démonstration|indicatif|estimé|sans IA|environ|inventé)[^'\n]*'", caseSensitive: false);
    final fautes = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      if (f.path.contains('externes')) continue; // consignes envoyées à l'IA, pas affichées
      for (final (i, ligne) in f.readAsLinesSync().indexed) {
        final t = ligne.trim();
        if (t.startsWith('//')) continue;
        if (interdit.hasMatch(ligne)) fautes.add('${f.path}:${i + 1} $t');
      }
    }
    expect(fautes, isEmpty);
  });
}
