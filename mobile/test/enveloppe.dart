import 'package:dbarti/demarrage.dart';
import 'package:dbarti/modeles/enumerations.dart';
import 'package:dbarti/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'aide.dart';

/// Un écran seul, avec les services et le thème de l'application.
Widget enveloppe(Dependances d, Widget ecran) => MultiProvider(
      providers: [
        Provider.value(value: d.depot),
        ChangeNotifierProvider.value(value: d.auth),
        ChangeNotifierProvider.value(value: d.profil),
        ChangeNotifierProvider.value(value: d.planning),
        ChangeNotifierProvider.value(value: d.courses),
        ChangeNotifierProvider.value(value: d.frigo),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: themeDbarti(),
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ecran,
      ),
    );

/// Leïla, 4 personnes, 260 DT, avec sa semaine et sa liste de courses.
Future<Dependances> familleAvecSemaine() async {
  final d = await preparer();
  final u = await d.auth.inscrire('Leïla Ben Salem', 'leila@exemple.tn', 'jasmin2024', true);
  final s = d.profil..demarrer();
  final t = d.depot;
  s
    ..enregistrerEtape(1, {
      'age': 38,
      'sexe': Sexe.femme,
      'tailleCm': 163,
      'poidsKg': 64.0,
      'activite': NiveauActivite.moderementActif,
    })
    ..enregistrerEtape(2, {'objectif': Objectif.equilibre})
    ..enregistrerEtape(3, {
      'regime': Regime.aucun,
      'allergies': [Allergene.arachides],
      'exclus': [t.ingredient('aubergine')],
    })
    ..enregistrerEtape(4, {
      'cuisinesPreferees': ['Orientale', 'Italienne'],
      'tempsMaxMinutes': 30,
    })
    ..enregistrerEtape(5, {'nbPersonnes': 4, 'budgetHebdoDT': 260.0, 'enseigne': t.enseigne('carrefour')})
    ..enregistrerEtape(6, {
      'equipements': [
        for (final e in [TypeEquipement.plaque, TypeEquipement.casserole, TypeEquipement.poele, TypeEquipement.microOndes])
          t.equipement(e),
      ],
    });
  await s.finaliserProfil(u);
  await d.courses.genererListe(await d.planning.genererSemaine(u));
  return d;
}
