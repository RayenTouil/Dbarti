import 'package:dbarti/modeles/enumerations.dart';
import 'package:dbarti/modeles/recette.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aide.dart';

void main() {
  group('Raison du refus (fiche recette)', () {
    test('allergie, aliment exclu, régime, appareil ; null si la recette est sûre', () async {
      final d = await preparer();
      final p = (await inscrireYasmine(d)).profil!;
      Future<String?> raison(String id) => d.planning.raisonDuRefus(d.depot.recette(id), p);
      expect(await raison('r-nouilles-cacahuete'), 'Allergie : arachides');
      expect(await raison('r-mechouia'), 'Aliment exclu : aubergine');
      expect(await raison('r-pizza-thon'), 'Il faut : four');
      expect(await raison('r-curry'), isNull); // le mixeur est remplacé par une fourchette
      p.regime = Regime.vegane;
      expect(await raison('r-porridge'), 'Régime végane');
    });
  });

  test('après la génération, chaque plat remplacé garde sa raison', () async {
    final d = await preparer(semaineFixe: true);
    final u = await inscrireYasmine(d);
    u.profil!.allergies = [Allergene.gluten];
    final p = await d.planning.genererSemaine(u);
    expect(d.planning.remplacements, isNotEmpty);
    expect(d.planning.remplacements.values.toSet(), contains('Allergie : gluten'));
    expect(d.planning.remplacements.keys.every((r) => p.repas.contains(r)), isTrue);
    expect(d.planning.remplacements.keys.any((r) => r.recette.contientAllergene([Allergene.gluten])), isFalse);
  });

  test('allergènes pas encore vérifiés : refusée pour une famille allergique, permise sinon', () async {
    final d = await preparer();
    final p = (await inscrireYasmine(d)).profil!;
    final r = Recette.depuisJson({...d.depot.recette('r-lentilles').versJson(), 'id': 'w-x', 'statut': 'a_verifier'}, d.depot);
    expect(await d.planning.raisonDuRefus(r, p), 'Allergènes pas encore vérifiés');
    p.allergies = [];
    expect(await d.planning.raisonDuRefus(r, p), isNull);
  });
}
