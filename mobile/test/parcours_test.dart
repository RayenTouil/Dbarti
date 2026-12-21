// Parcours complets, de l'écran de bienvenue à la semaine, avec les vrais services.
import 'package:dbarti/app.dart';
import 'package:dbarti/demarrage.dart';
import 'package:dbarti/externes/agent_ia.dart';
import 'package:dbarti/externes/agent_ia_local.dart';
import 'package:dbarti/externes/identite.dart';
import 'package:dbarti/modeles/adaptation.dart';
import 'package:dbarti/modeles/enumerations.dart';
import 'package:dbarti/modeles/equipement.dart';
import 'package:dbarti/modeles/profil_nutritionnel.dart';
import 'package:dbarti/modeles/recette.dart';
import 'package:dbarti/modeles/repas.dart';
import 'package:dbarti/outils/format.dart';
import 'package:dbarti/outils/horloge.dart';
import 'package:flutter/material.dart' hide Adaptation;
import 'package:dbarti/services/nutritionniste.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aide.dart';

/// Dans l'application, les nombres utilisent une espace insécable.
String _n(String s) => s.replaceAll(' ', '\u00A0');

void _telephone(WidgetTester t) {
  t.view
    ..physicalSize = const Size(1080, 2400) // 360 × 800 dp
    ..devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

Future<void> _appuyer(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<Dependances> _yasmine(WidgetTester t) async => (await t.runAsync(() async {
      final d = await preparer(semaineFixe: true);
      await d.planning.genererSemaine(await inscrireYasmine(d));
      return d;
    }))!;

/// Ouvre l'application ; l'introduction du premier lancement est déjà vue, sauf si [intro].
Future<void> _ouvrir(WidgetTester t, Dependances d, {bool intro = false}) async {
  if (!intro) await t.runAsync(d.marquerIntroVue);
  await t.pumpWidget(AppDbarti(dependances: d));
  await t.pumpAndSettle();
}

/// Appuie sur « + » ou « − » jusqu'à la valeur voulue.
Future<void> _regler(WidgetTester t, String cle, int ecart) async {
  final bouton = find.descendant(of: find.byKey(Key(cle)), matching: find.byType(IconButton));
  await t.ensureVisible(find.byKey(Key(cle)));
  await t.pumpAndSettle();
  for (var i = 0; i < ecart.abs(); i++) {
    await t.tap(ecart < 0 ? bouton.first : bouton.last);
    await t.pump();
  }
  await t.pumpAndSettle();
}

void main() {
  testWidgets('inscription, questionnaire, semaine', (t) async {
    _telephone(t);
    final d = (await t.runAsync(preparer))!;
    await _ouvrir(t, d, intro: true);
    // Premier lancement : l'introduction, qu'on peut passer ; elle ne revient plus ensuite.
    expect(find.text('Bienvenue chez Dbarti'), findsOneWidget);
    await _appuyer(t, find.byKey(const Key('intro-suivant')));
    expect(find.text('Dis-nous qui mange à ta table'), findsOneWidget);
    await _appuyer(t, find.byKey(const Key('intro-passer')).last);
    expect(d.introVue, isTrue);
    expect(await t.runAsync(() => d.base.reglage('intro-vue')), 'oui');
    await _appuyer(t, find.text('Créer un compte'));

    await t.enterText(find.byKey(const Key('champ-nom')), 'Yasmine Trabelsi');
    await t.enterText(find.byKey(const Key('champ-email')), 'yasmine@exemple');
    await t.enterText(find.byKey(const Key('champ-mot-de-passe')), 'soleil2024');
    await _appuyer(t, find.byKey(const Key('bouton-continuer-inscription')));
    expect(find.textContaining('Adresse incomplète'), findsOneWidget);
    expect(find.textContaining('Cochez la case', skipOffstage: false), findsOneWidget);
    await t.enterText(find.byKey(const Key('champ-email')), 'yasmine@exemple.tn');
    await _appuyer(t, find.byKey(const Key('case-consentement')));
    await _appuyer(t, find.byKey(const Key('bouton-continuer-inscription')));

    // 1. Corps : une réponse manquante est demandée, puis les calories se calculent en direct
    expect(find.text('Votre corps'), findsOneWidget);
    expect(find.text('Vos calories se calculent ici.'), findsOneWidget);
    await _appuyer(t, find.byKey(const Key('bouton-questionnaire')));
    expect(find.textContaining('Choisissez Femme ou Homme'), findsOneWidget);
    await _appuyer(t, find.text('Femme'));
    await _regler(t, 'curseur-age', -9); // 30 → 21
    await _regler(t, 'curseur-poids', -7); // 65 → 58
    await _appuyer(t, find.byKey(const Key('activite-moderementActif')));
    await t.drag(find.byType(ListView), const Offset(0, 3000));
    await t.pumpAndSettle();
    expect(find.textContaining(_n('2 090')), findsOneWidget);
    await _appuyer(t, find.byKey(const Key('bouton-questionnaire')));

    // 2. Objectif
    await _appuyer(t, find.byKey(const Key('objectif-glycemie')));
    expect(find.byKey(const Key('avertissement-medecin')), findsOneWidget);
    await _appuyer(t, find.byKey(const Key('objectif-equilibre')));
    expect(find.byKey(const Key('avertissement-medecin')), findsNothing);
    await _appuyer(t, find.byKey(const Key('bouton-questionnaire')));

    // 3. Contraintes
    expect(find.text('Ce qu’on ne mange pas'), findsOneWidget);
    await _appuyer(t, find.byKey(const Key('allergie-arachides')));
    await _appuyer(t, find.byKey(const Key('ajouter-aliment')));
    await _appuyer(t, find.byKey(const Key('aliment-aubergine')));
    expect(find.byKey(const Key('exclu-aubergine')), findsOneWidget);
    await _appuyer(t, find.byKey(const Key('bouton-questionnaire')));

    // 4. Goûts, 5. Table
    expect(find.text('Passer'), findsOneWidget);
    await _appuyer(t, find.byKey(const Key('cuisine-Italienne')));
    await _appuyer(t, find.byKey(const Key('bouton-questionnaire')));
    await _regler(t, 'curseur-budget', -2); // 100 → 90
    expect(find.textContaining('12,857'), findsOneWidget);
    await _appuyer(t, find.byKey(const Key('enseigne-carrefour')));
    await _appuyer(t, find.byKey(const Key('bouton-questionnaire')));

    // 6. Cuisine : le compteur de recettes suit les appareils
    for (final a in ['plaque', 'casserole', 'poele', 'microOndes']) {
      await _appuyer(t, find.byKey(Key('equipement-$a')));
    }
    expect(find.textContaining('recettes sur 22', findRichText: true), findsOneWidget);
    await _appuyer(t, find.text('Créer mon profil'));
    await t.pumpAndSettle(const Duration(seconds: 3));

    expect(find.text('${_n('2 090')} kcal'), findsOneWidget);
    expect(find.text('94 g'), findsOneWidget);
    await _appuyer(t, find.byKey(const Key('bouton-generer')));
    await t.pumpAndSettle(const Duration(milliseconds: 120));
    expect(find.text('21 repas vérifiés'), findsOneWidget);
    await _appuyer(t, find.byKey(const Key('voir-semaine')));

    // Accueil : le plat du moment (mardi 9 h), sans calendrier
    expect(find.text('Bonjour Yasmine'), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('carte-panier')), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text(_n(formaterDT(d.planning.planning!.coutEstime()))), findsOneWidget);
    expect(d.planning.planning!.repas, hasLength(21));
    expect(d.auth.utilisateurCourant!.plannings, hasLength(1));
    await _appuyer(t, find.byKey(const Key('voir-7-jours')));
    expect(find.text('Lundi 23'), findsOneWidget);
  });

  testWidgets('mot de passe oublié : le lien est envoyé depuis l’écran de connexion', (t) async {
    _telephone(t);
    final identite = IdentiteMemoire();
    final d = (await t.runAsync(() async {
      final d = await preparer(identite: identite);
      await inscrireYasmine(d);
      d.auth.seDeconnecter();
      return d;
    }))!;
    await _ouvrir(t, d);
    await _appuyer(t, find.text('J’ai un compte'));
    await t.enterText(find.byKey(const Key('connexion-email')), 'yasmine@exemple.tn');
    await _appuyer(t, find.byKey(const Key('mot-de-passe-oublie')));
    await _appuyer(t, find.byKey(const Key('envoyer-lien')));
    expect(find.byKey(const Key('lien-envoye')), findsOneWidget);
    expect(identite.liensEnvoyes, ['yasmine@exemple.tn']);
  });

  testWidgets('courses : total, reste et « déjà à la maison »', (t) async {
    _telephone(t);
    final d = await _yasmine(t);
    await _ouvrir(t, d);
    await _appuyer(t, find.text('Courses').last);
    expect(find.text(_n('85,400 DT')), findsOneWidget);
    expect(find.text('Il reste ${_n('4,600 DT')} sur 90'), findsOneWidget);
    await _appuyer(t, find.byKey(const Key('article-datte')));
    expect(find.text('Dans votre frigo'), findsOneWidget); // cocher range les dattes au frigo
    expect(d.frigo.frigo.articles.single.ingredient.id, 'datte');
    expect(d.courses.liste!.totalDT, closeTo(78.900, 1e-9));
    await t.scrollUntilVisible(find.byKey(const Key('article-huile-olive')), 200, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('Au marché'), findsOneWidget);
  });

  testWidgets('connexion : mauvais mot de passe, puis le bon', (t) async {
    _telephone(t);
    final d = await _yasmine(t);
    d.auth.seDeconnecter();
    await _ouvrir(t, d);
    await _appuyer(t, find.text('J’ai un compte'));
    await t.enterText(find.byKey(const Key('connexion-email')), 'yasmine@exemple.tn');
    await t.enterText(find.byKey(const Key('connexion-mot-de-passe')), 'mauvais123');
    await _appuyer(t, find.byKey(const Key('bouton-se-connecter')));
    expect(find.text('E-mail ou mot de passe incorrect'), findsOneWidget);
    await t.enterText(find.byKey(const Key('connexion-mot-de-passe')), 'soleil2024');
    await _appuyer(t, find.byKey(const Key('bouton-se-connecter')));
    expect(find.text('Bonjour Yasmine'), findsOneWidget);
  });

  testWidgets('profil : ajouter une allergie corrige la semaine et le dit', (t) async {
    _telephone(t);
    final d = await _yasmine(t);
    await _ouvrir(t, d);
    await _appuyer(t, find.text('Profil'));
    await _appuyer(t, find.byKey(const Key('modifier-3')));
    await _appuyer(t, find.byKey(const Key('allergie-gluten')));
    await _appuyer(t, find.text('Enregistrer'));
    expect(find.textContaining('Semaine revérifiée'), findsOneWidget);
    expect(d.planning.planning!.repas.any((r) => r.recette.contientAllergene([Allergene.gluten])), isFalse);
  });

  testWidgets('profil : un budget plus bas signale le dépassement sur l’accueil', (t) async {
    _telephone(t);
    final d = await _yasmine(t);
    await _ouvrir(t, d);
    await _appuyer(t, find.text('Profil'));
    await _appuyer(t, find.byKey(const Key('modifier-5')));
    await _regler(t, 'curseur-budget', -2); // 90 → 80
    await _appuyer(t, find.text('Enregistrer'));
    expect(d.planning.depassement!.ecart, closeTo(5.400, 1e-9));
    await _appuyer(t, find.text('Semaine'));
    await t.scrollUntilVisible(find.byKey(const Key('depassement')), 200, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('dépasse votre budget de 5,400'), findsOneWidget);
  });

  testWidgets('visiteur : lit et cherche les recettes ; le reste demande un compte', (t) async {
    _telephone(t);
    final d = (await t.runAsync(preparer))!;
    await _ouvrir(t, d);
    await _appuyer(t, find.text('Voir les recettes'));
    await t.enterText(find.byKey(const Key('chercher-recette')), 'curry');
    await t.pumpAndSettle();
    await _appuyer(t, find.byKey(const Key('recette-r-curry')));
    expect(find.byKey(const Key('commencer')), findsNothing);
    expect(find.text('Créer un compte'), findsOneWidget);
    await _appuyer(t, find.byTooltip('Retour'));
    await _appuyer(t, find.text('Profil'));
    expect(find.text('Votre semaine vous attend'), findsOneWidget);
    expect(d.auth.utilisateurCourant, isNull);
  });

  testWidgets('recettes : « Sûres pour nous » cache l’interdit ; sa fiche l’annonce et bloque la cuisine', (t) async {
    _telephone(t);
    final d = await _yasmine(t);
    await _ouvrir(t, d);
    await _appuyer(t, find.text('Recettes'));
    await t.enterText(find.byKey(const Key('chercher-recette')), 'cacahuète');
    await t.pumpAndSettle();
    expect(find.text('Aucune recette'), findsOneWidget);
    await _appuyer(t, find.byKey(const Key('filtre-sures')));
    await _appuyer(t, find.byKey(const Key('recette-r-nouilles-cacahuete')));
    expect(find.textContaining('Allergie : arachides'), findsOneWidget);
    await _appuyer(t, find.byKey(const Key('commencer')));
    expect(find.byKey(const Key('consigne')), findsNothing);
  });

  testWidgets('cuisine : le minuteur continue quand on change d’étape', (t) async {
    _telephone(t);
    final d = await _yasmine(t);
    await _ouvrir(t, d);
    await _appuyer(t, find.byKey(const Key('moment-dejeuner')));
    final plat = d.planning.planning!.repasDe(jourSeul(maintenant()), TypeRepas.dejeuner).recette;
    final etape = plat.etapes.indexWhere((e) => e.dureeMinuteur != null);
    expect(etape, isNonNegative);
    await _appuyer(t, find.byKey(const Key('voir-recette')));
    await _appuyer(t, find.byKey(const Key('commencer')));
    for (var i = 0; i < etape; i++) {
      await _appuyer(t, find.byKey(const Key('etape-suivante')));
    }
    await _appuyer(t, find.byKey(const Key('bouton-minuteur')));
    await t.pump(const Duration(seconds: 2));
    await t.tap(etape == plat.etapes.length - 1 ? find.text('Avant') : find.byKey(const Key('etape-suivante')));
    await t.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('minuteur-autre-etape')), findsOneWidget);
  });

  testWidgets('panne de l’IA : message, ancienne semaine gardée, « Réessayer » marche', (t) async {
    _telephone(t);
    final agent = _AgentEnPanne();
    final d = (await t.runAsync(() async {
      final d = await preparer(agent: agent);
      agent.local = AgentIALocal(d.depot);
      await d.planning.genererSemaine(await inscrireYasmine(d));
      return d;
    }))!;
    final ancienne = d.planning.planning;
    await _ouvrir(t, d);
    await _appuyer(t, find.byKey(const Key('voir-7-jours')));
    agent.panne = true;
    await _appuyer(t, find.byTooltip('Refaire la semaine'));
    expect(find.text('L’assiette est vide'), findsOneWidget);
    expect(d.planning.planning, same(ancienne));
    agent.panne = false;
    await _appuyer(t, find.text('Réessayer'));
    await t.pumpAndSettle(const Duration(milliseconds: 120));
    expect(find.text('21 repas vérifiés'), findsOneWidget);
  });
}

class _AgentEnPanne implements AgentIA {
  late AgentIALocal local;
  bool panne = false;

  @override
  bool get secours => false;

  @override
  Future<List<Repas>> composerMenus(ProfilNutritionnel p, {int variante = 0, List<Set<Recette>> historique = const [], List<Reserve> reserve = const [], int premierJour = 0}) async =>
      panne ? throw ErreurAgentIA('L’IA ne répond pas.') : local.composerMenus(p, variante: variante);

  @override
  Future<List<Adaptation>> adapterRecette(Recette r, List<Equipement> manquants) => local.adapterRecette(r, manquants);
}
