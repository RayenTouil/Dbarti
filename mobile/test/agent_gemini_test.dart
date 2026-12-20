import 'dart:convert';

import 'package:dbarti/externes/agent_ia_gemini.dart';
import 'package:dbarti/externes/agent_ia_local.dart';
import 'package:dbarti/modeles/enumerations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aide.dart';

String _semaine(String Function(int jour, TypeRepas t) plat, {String avec = ''}) => jsonEncode({
      'jours': [
        for (var j = 0; j < 7; j++) {for (final t in TypeRepas.values) t.name: {'plat': plat(j, t), 'avec': avec}},
      ],
    });

void main() {
  test('la semaine choisie par Gemini est utilisée ; Gemini ne voit ni nom ni allergie ni plat interdit', () async {
    final d = await preparer();
    final u = await inscrireYasmine(d);
    final consignes = <String>[];
    final proposee = [for (final r in await AgentFixe(d.depot).composerMenus(u.profil!)) r.recette.id];
    final agent = AgentIAGemini(d.depot, (consigne, _) async {
      consignes.add(consigne);
      return _semaine((j, t) => proposee[3 * j + t.index]);
    });
    final menus = await agent.composerMenus(u.profil!, variante: 2);
    expect(menus, hasLength(21));
    final gardes = [for (var i = 0; i < 21; i++) if (menus[i].recette.id == proposee[i]) i];
    expect(gardes.length, greaterThanOrEqualTo(12), reason: 'le code ne change que ce qui s’éloigne des besoins');
    expect(agent.secours, isFalse);
    final c = consignes.single;
    expect(c, isNot(contains('Yasmine')));
    expect(c, isNot(contains('arachide')));
    expect(c, isNot(contains('r-nouilles-cacahuete')));
    expect(c, contains('Version 3'));
    expect(c, contains('Au moins 60 % des repas viennent de ce pays : Tunisie'));
    expect(c, contains('${u.profil!.proteinesG} g de protéines'));
  });

  test('plat interdit, inventé ou servi au mauvais repas : remplacé par le choix du code', () async {
    final d = await preparer();
    final u = await inscrireYasmine(d);
    final agent = AgentIAGemini(d.depot, (_, _) async => _semaine((j, t) => j.isEven ? 'r-nouilles-cacahuete' : 'r-inventee'));
    final menus = await agent.composerMenus(u.profil!);
    final local = await AgentIALocal(d.depot).composerMenus(u.profil!);
    expect([for (final r in menus) r.recette.id], [for (final r in local) r.recette.id]);
    expect(agent.secours, isTrue);
  });

  test('Gemini injoignable ou réponse illisible : semaine composée sans IA', () async {
    final d = await preparer();
    final u = await inscrireYasmine(d);
    final panne = AgentIAGemini(d.depot, (_, _) async => throw StateError('limite gratuite atteinte'));
    expect(await panne.composerMenus(u.profil!), hasLength(21));
    expect(panne.secours, isTrue);
    final illisible = AgentIAGemini(d.depot, (_, _) async => 'pas du JSON');
    expect(await illisible.composerMenus(u.profil!), hasLength(21));
    expect(illisible.secours, isTrue);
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
