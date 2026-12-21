import 'package:dbarti/demarrage.dart';
import 'package:dbarti/donnees/base_de_donnees.dart';
import 'package:dbarti/donnees/depot_donnees.dart';
import 'package:dbarti/donnees/source_donnees.dart';
import 'package:dbarti/externes/agent_ia.dart';
import 'package:dbarti/externes/agent_ia_local.dart';
import 'package:dbarti/externes/identite.dart';
import 'package:dbarti/modeles/enumerations.dart';
import 'package:dbarti/modeles/profil_nutritionnel.dart';
import 'package:dbarti/modeles/recette.dart';
import 'package:dbarti/modeles/repas.dart';
import 'package:dbarti/modeles/utilisateur.dart';
import 'package:dbarti/outils/horloge.dart';
import 'package:dbarti/services/nutritionniste.dart';
import 'package:flutter_test/flutter_test.dart';

/// Mardi 24 novembre 2026 : la semaine des tests va du lundi 23 au dimanche 29.
final aujourdhuiDesTests = DateTime(2026, 11, 24, 9);

/// Une semaine toujours identique, pour vérifier les prix et les quantités au millime près.
class AgentFixe extends AgentIALocal {
  AgentFixe(super.depot);

  static const _plats = [
    'r-porridge', 'r-curry', 'r-penne-thon', 'r-yaourt-avoine', 'r-wrap-poulet', 'r-riz-pois-chiches', 'r-omelette', //
    'r-poulet-saute', 'r-penne-tomate', 'r-fruits-avoine', 'r-curry', 'r-ojja', 'r-yaourt-avoine', 'r-ojja', 'r-poulet-saute',
    'r-porridge', 'r-riz-pois-chiches', 'r-penne-thon', 'r-omelette', 'r-penne-tomate', 'r-dorade',
  ];

  @override
  Future<List<Repas>> composerMenus(ProfilNutritionnel p, {int variante = 0, List<Set<Recette>> historique = const [], List<Reserve> reserve = const [], int premierJour = 0}) async =>
      enRepas(p, [for (final id in _plats) Menu(depot.recette(id))]);
}

/// Prépare l'application avec une base en mémoire et l'horloge fixée.
Future<Dependances> preparer({bool semaineFixe = false, AgentIA? agent, bool collecter = false, BaseDeDonnees? base, Identite? identite, SourceDonnees? source}) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  maintenant = () => aujourdhuiDesTests;
  final choisi = agent ?? (semaineFixe ? AgentFixe(await DepotDonnees.charger()) : null);
  return Dependances.creer(base: base ?? BaseDeDonneesMemoire(), agent: choisi, collecter: collecter, identite: identite, source: source);
}

/// Crée le compte de Yasmine et remplit les 6 étapes du questionnaire (persona de la semaine 2).
Future<Utilisateur> inscrireYasmine(Dependances d) async {
  final u = await d.auth.inscrire('Yasmine Trabelsi', 'yasmine@exemple.tn', 'soleil2024', true);
  final s = d.profil..demarrer();
  final depot = d.depot;
  expect(s.enregistrerEtape(1, {
    'age': 21,
    'sexe': Sexe.femme,
    'tailleCm': 165,
    'poidsKg': 58.0,
    'activite': NiveauActivite.moderementActif,
  }), isTrue);
  expect(s.enregistrerEtape(2, {'objectif': Objectif.equilibre}), isTrue);
  expect(s.enregistrerEtape(3, {
    'regime': Regime.aucun,
    'allergies': [Allergene.arachides],
    'exclus': [depot.ingredient('aubergine')],
  }), isTrue);
  expect(s.enregistrerEtape(4, {
    'cuisinesPreferees': ['Italienne', 'Indienne', 'Mexicaine'],
    'tempsMaxMinutes': 30,
  }), isTrue);
  expect(s.enregistrerEtape(5, {
    'nbPersonnes': 1,
    'budgetHebdoDT': 90.0,
    'enseigne': depot.enseigne('carrefour'),
  }), isTrue);
  expect(s.enregistrerEtape(6, {
    'equipements': [
      for (final t in [TypeEquipement.plaque, TypeEquipement.casserole, TypeEquipement.poele, TypeEquipement.microOndes])
        depot.equipement(t),
    ],
  }), isTrue);
  await s.finaliserProfil(u);
  return u;
}
