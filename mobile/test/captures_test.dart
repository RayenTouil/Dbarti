// Captures d'écran dessinées par Flutter avec les vraies polices (360 × 800 dp).
// Ignoré par défaut. Pour régénérer les images de docs/captures :
//   python outils/donnees_en_ligne.py build/donnees_en_ligne.json   (les vraies recettes, sans compte)
//   flutter test --dart-define=CAPTURES=true --update-goldens test/captures_test.dart
// Les photos des plats viennent de Wikimedia Commons : il faut Internet.
import 'dart:convert';
import 'dart:io';

import 'package:dbarti/donnees/source_donnees.dart';
import 'package:dbarti/demarrage.dart';
import 'package:dbarti/ecrans/coquille_onglets.dart';
import 'package:dbarti/ecrans/ecran_00_intro.dart';
import 'package:dbarti/ecrans/ecran_01_bienvenue.dart';
import 'package:dbarti/ecrans/ecran_02_inscription.dart';
import 'package:dbarti/ecrans/ecran_03_connexion.dart';
import 'package:dbarti/ecrans/ecran_11_profil_nutritionnel.dart';
import 'package:dbarti/ecrans/ecran_12_generation.dart';
import 'package:dbarti/ecrans/ecran_12_semaine.dart';
import 'package:dbarti/ecrans/ecran_14_recette.dart';
import 'package:dbarti/ecrans/ecran_15_mode_cuisine.dart';
import 'package:dbarti/ecrans/ecran_17_achat.dart';
import 'package:dbarti/ecrans/ecran_questionnaire.dart';
import 'package:dbarti/modeles/enumerations.dart';
import 'package:dbarti/modeles/frigo.dart';
import 'package:dbarti/outils/horloge.dart';
import 'package:dbarti/ecrans/ecran_20_frigo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aide.dart';
import 'enveloppe.dart';

const _actif = bool.fromEnvironment('CAPTURES');

/// Les données publiques de Firestore, déjà téléchargées.
class _SourceTelechargee implements SourceDonnees {
  @override
  Future<DonneesCommunes> charger() async {
    final base = await SourceFichiers().charger();
    final j = jsonDecode(File('build/donnees_en_ligne.json').readAsStringSync()) as Map<String, dynamic>;
    Map<String, Map<String, dynamic>> table(Object? t) => (t as Map<String, dynamic>).cast<String, Map<String, dynamic>>();
    base.ingredients.addAll(table(j['ingredients']));
    base.recettes.addAll(table(j['recettes']));
    base.enseignes.addAll(table(j['enseignes']));
    base.catalogues['carrefour'] = {
      'dateMiseAJour': maintenant().toIso8601String(),
      'produits': [...table((j['produits'] as Map)['carrefour']).values],
    };
    return base;
  }
}

/// Les tests bloquent le réseau : les captures ont besoin des vraies photos.
class _Reseau extends HttpOverrides {}

/// Sonia, 38 ans, Sfax, deux enfants : 4 personnes, 260 DT, sans four ni mixeur, et un frigo déjà entamé.
Future<Dependances> _sonia() async {
  final d = await preparer(source: _SourceTelechargee());
  final u = await d.auth.inscrire('Sonia Ben Salem', 'sonia@exemple.tn', 'jasmin2024', true);
  final s = d.profil..demarrer();
  s
    ..enregistrerEtape(1, {'age': 38, 'sexe': Sexe.femme, 'tailleCm': 163, 'poidsKg': 64.0, 'activite': NiveauActivite.moderementActif})
    ..enregistrerEtape(2, {'objectif': Objectif.equilibre})
    ..enregistrerEtape(3, {'regime': Regime.aucun, 'allergies': <Allergene>[], 'exclus': [d.depot.ingredient('aubergine')]})
    ..enregistrerEtape(4, {'cuisinesPreferees': ['Tunisienne', 'Italienne'], 'tempsMaxMinutes': 45})
    ..enregistrerEtape(5, {'nbPersonnes': 4, 'budgetHebdoDT': 260.0, 'enseigne': d.depot.enseigne('carrefour')})
    ..enregistrerEtape(6, {
      'equipements': [
        for (final e in [TypeEquipement.plaque, TypeEquipement.casserole, TypeEquipement.poele, TypeEquipement.microOndes]) d.depot.equipement(e),
      ],
    });
  await s.finaliserProfil(u);
  final jour = jourSeul(maintenant());
  for (final (id, q, unite, dans) in [
    ('poulet', 600.0, 'g', 1),
    ('yaourt', 4.0, 'pot', 2),
    ('tomate', 800.0, 'g', 4),
    ('oeuf', 6.0, 'pièce', 14),
  ]) {
    await d.frigo.ajouter(d.depot.ingredient(id), q, unite, limite: jour.add(Duration(days: dans)), limiteChoisie: true);
  }
  await d.frigo.ajouter(d.depot.ingredient('dorade'), 800, 'g', rangement: Rangement.congelateur);
  await d.frigo.ajouter(d.depot.ingredient('riz'), 1000, 'g');
  await d.courses.genererListe(await d.planning.genererSemaine(u));
  return d;
}

/// Les images de l'écran affiché : fichiers de l'application et photos en ligne.
Set<ImageProvider> _images(WidgetTester t) => {
      for (final i in t.widgetList<Image>(find.byType(Image, skipOffstage: false))) i.image,
      for (final b in t.widgetList<DecoratedBox>(find.byType(DecoratedBox, skipOffstage: false)))
        if (b.decoration case BoxDecoration(:final image?)) image.image,
    };

/// Met une photo en ligne dans le cache d'images de Flutter ; le fichier est gardé dans build/photos.
Future<void> _telecharger(String url) async {
  final f = File('build/photos/${url.hashCode.toUnsigned(32)}');
  if (!f.existsSync()) {
    final client = HttpOverrides.runWithHttpOverrides(HttpClient.new, _Reseau());
    for (var essai = 0; essai < 4 && !f.existsSync(); essai++) {
      final r = await (await client.getUrl(Uri.parse(url))).close();
      final octets = [await for (final b in r) ...b];
      if (r.statusCode == 200) {
        f.createSync(recursive: true);
        f.writeAsBytesSync(octets);
      } else {
        await Future<void>.delayed(Duration(seconds: 2 << essai));
      }
    }
    client.close();
  }
  if (!f.existsSync()) return debugPrint('Photo absente : $url');
  final image = await decodeImageFromList(f.readAsBytesSync());
  PaintingBinding.instance.imageCache
      .putIfAbsent(NetworkImage(url), () => OneFrameImageStreamCompleter(Future.value(ImageInfo(image: image))));
}

void main() {
  void capture(String nom, Widget Function(Dependances d) ecran, {Future<void> Function(WidgetTester t)? puis, bool allergique = false}) =>
      testWidgets(nom, (t) async {
        t.view
          ..physicalSize = const Size(720, 1600)
          ..devicePixelRatio = 2;
        addTearDown(t.view.reset);
        PaintingBinding.instance.imageCache.maximumSizeBytes = 1 << 30;
        Future<void> ouvrir() async {
          final d = (await t.runAsync(allergique ? familleAvecSemaine : _sonia))!; // la même semaine à chaque fois
          await t.pumpWidget(enveloppe(d, ecran(d)));
          await t.pumpAndSettle(const Duration(milliseconds: 120));
          await puis?.call(t);
          await t.pumpAndSettle();
        }

        // Une fois pour savoir quelles photos il faut, une fois avec les photos prêtes.
        await ouvrir();
        final images = _images(t);
        await t.pumpWidget(const SizedBox());
        PaintingBinding.instance.imageCache
          ..clear()
          ..clearLiveImages();
        await t.runAsync(() => Future.wait([for (final i in images) if (i is NetworkImage) _telecharger(i.url)]));
        await ouvrir();
        await t.runAsync(() async {
          for (final i in _images(t)) {
            if (i is! NetworkImage) await precacheImage(i, t.element(find.byType(MaterialApp)));
          }
        });
        await t.pumpAndSettle();
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../../docs/captures/$nom.png'));
      }, skip: !_actif);

  Widget etape(Dependances d, int n) {
    d.profil.demarrer();
    return EcranQuestionnaire(etapeAModifier: n);
  }

  EcranRecette fiche(Dependances d) =>
      EcranRecette.duRepas(d.planning.planning!.repasDe(d.planning.planning!.dateDebut, TypeRepas.dejeuner));

  Future<void> appuyer(WidgetTester t, String cle) async {
    await t.tap(find.byKey(Key(cle)));
    await t.pumpAndSettle();
  }

  for (var i = 0; i < 6; i++) {
    capture('00_intro_${i + 1}', (d) => EcranIntro(fini: () async {}), puis: (t) async {
      for (var k = 0; k < i; k++) {
        await t.tap(find.byKey(const Key('intro-suivant')));
        await t.pumpAndSettle();
      }
    });
  }
  capture('01_bienvenue', (d) => const EcranBienvenue());
  capture('01v_visiteur', (d) => const CoquilleVisiteur());
  capture('01r_compte_demande', (d) => const CoquilleVisiteur(), puis: (t) => t.tap(find.text('Courses')));
  capture('02E_inscription_erreur', (d) => const EcranInscription(), puis: (t) async {
    await t.enterText(find.byKey(const Key('champ-nom')), 'Sonia Ben Salem');
    await t.enterText(find.byKey(const Key('champ-email')), 'sonia@exemple');
    await appuyer(t, 'bouton-continuer-inscription');
    FocusManager.instance.primaryFocus?.unfocus();
  });
  capture('03_connexion', (d) => const EcranConnexion());
  for (final (n, nom) in [(1, 'corps'), (2, 'objectif'), (3, 'contraintes'), (4, 'gouts'), (5, 'table'), (6, 'cuisine')]) {
    capture('0${n + 3}_$nom', (d) => etape(d, n));
  }
  capture('11_besoin', (d) => const EcranProfilNutritionnel());
  capture('12g_generation', (d) => const EcranGeneration());
  capture('12_aujourdhui', (d) => const CoquilleOnglets(),
      puis: (t) => appuyer(t, 'moment-dejeuner'));
  capture('12m_matin', (d) => const CoquilleOnglets());
  capture('12s_semaine', (d) => const EcranSemaine());
  capture('13_remplacer', (d) => const CoquilleOnglets(), puis: (t) => appuyer(t, 'remplacer'));
  capture('14_recette', fiche);
  capture('14R_recette_refusee', (d) => EcranRecette(recette: d.depot.recette('r-nouilles-cacahuete')), allergique: true);
  capture('15_cuisine', (d) => EcranModeCuisine(recette: d.depot.recette('r-curry')), puis: (t) async {
    await appuyer(t, 'etape-suivante');
  });
  capture('16_courses', (d) => const CoquilleOnglets(ongletInitial: Onglet.courses));
  capture('17_achat', (d) => const EcranAchat());
  capture('18_profil', (d) => const CoquilleOnglets(ongletInitial: Onglet.profil));
  capture('19_recettes', (d) => const CoquilleOnglets(ongletInitial: Onglet.recettes));
  capture('20_frigo', (d) => const CoquilleOnglets(ongletInitial: Onglet.frigo));
  capture('20a_frigo_aliment', (d) => const EcranFrigo(), puis: (t) => t.tap(find.byKey(const Key('vite-poulet'))));
}
