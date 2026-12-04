import 'package:dbarti/externes/agent_ia_serveur.dart';
import 'package:dbarti/modeles/enumerations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aide.dart';

void main() {
  test('la semaine choisie par le serveur est utilisée, puis vérifiée par le code', () async {
    final d = await preparer();
    final u = await inscrireYasmine(d);
    final appels = <Map<String, dynamic>>[];
    final agent = AgentIAServeur(d.depot, (nom, donnees) async {
      appels.add({'nom': nom, ...donnees});
      return {
        'repas': [
          for (var j = 0; j < 7; j++)
            for (final t in TypeRepas.values)
              {'jour': j, 'type': t.name, 'recette': t == TypeRepas.petitDejeuner ? 'r-omelette' : 'r-lentilles'},
        ],
      };
    });
    final menus = await agent.composerMenus(u.profil!, variante: 2);
    expect(appels.single, {'nom': 'composerSemaine', 'variante': 2});
    expect(menus, hasLength(21));
    expect(menus.first.recette.id, 'r-omelette');
    expect(menus.first.portions, 1);
    expect(agent.secours, isFalse);
  });

  test('serveur injoignable ou réponse fausse : semaine composée sans IA', () async {
    final d = await preparer();
    final u = await inscrireYasmine(d);
    final panne = AgentIAServeur(d.depot, (_, _) async => throw StateError('hors ligne'));
    expect(await panne.composerMenus(u.profil!), hasLength(21));
    expect(panne.secours, isTrue);
    final fausse = AgentIAServeur(d.depot, (_, _) async => {'repas': [
          for (var i = 0; i < 21; i++) {'jour': i ~/ 3, 'type': 'diner', 'recette': 'r-inventee'},
        ]});
    expect(await fausse.composerMenus(u.profil!), hasLength(21));
    expect(fausse.secours, isTrue);
  });

  test('« Refaire la semaine » ne redonne pas les mêmes menus', () async {
    final d = await preparer();
    final u = await inscrireYasmine(d);
    final a = [for (final r in (await d.planning.genererSemaine(u)).repas) r.recette.id];
    final b = [for (final r in (await d.planning.genererSemaine(u)).repas) r.recette.id];
    var differents = 0;
    for (var i = 0; i < 21; i++) {
      if (a[i] != b[i]) differents++;
    }
    expect(differents, greaterThan(7));
  });
}
