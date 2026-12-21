import 'package:flutter/foundation.dart';

import '../externes/agent_ia.dart';
import '../modeles/adaptation.dart';
import '../modeles/catalogue.dart';
import '../modeles/enumerations.dart';
import '../modeles/planning_semaine.dart';
import '../modeles/profil_nutritionnel.dart';
import '../modeles/recette.dart';
import '../modeles/referentiel.dart';
import '../modeles/repas.dart';
import '../modeles/utilisateur.dart';
import '../outils/horloge.dart';
import 'nutritionniste.dart';
import 'service_authentification.dart';
import 'service_courses.dart';
import 'service_frigo.dart';

/// «contrôleur» ServicePlanning — cas « Générer le planning » (séquence 3) et
/// « Remplacer un repas » (séquence 4). Il utilise l'agent IA, mais c'est lui seul
/// qui décide qu'une recette est sûre : « l'IA propose, le code vérifie ».
class ServicePlanning extends ChangeNotifier {
  ServicePlanning(this._agent, this._auth, this._courses, this._referentiel, {ServiceFrigo? frigo}) : _frigo = frigo;

  final AgentIA _agent;
  final ServiceAuthentification _auth;
  final ServiceCourses _courses;
  final Referentiel _referentiel;
  final ServiceFrigo? _frigo;

  bool _enCours = false;
  String? _erreur;
  Depassement? _depassement;
  Future<PlanningSemaine>? _generation;
  int _platsRemplaces = 0;
  int _variante = 0;
  Map<Repas, String> _remplacements = {};

  bool get enCours => _enCours;

  /// Message à afficher avec le bouton « Réessayer » si l'agent n'a pas répondu.
  String? get erreur => _erreur;

  /// Écart au budget et repas les plus chers, si le panier dépasse le budget.
  Depassement? get depassement => _depassement;

  /// Vrai si la dernière semaine a été composée sans l'IA (serveur injoignable).
  bool get sansIA => _agent.secours;

  /// Nombre de plats changés par la dernière revérification (message de l'écran Profil).
  int get platsRemplaces => _platsRemplaces;

  /// Repas dont la recette proposée par l'agent a été refusée, avec la raison.
  Map<Repas, String> get remplacements => Map.unmodifiable(_remplacements);

  PlanningSemaine? get planning => _auth.utilisateurCourant?.planningCourant;

  /// Séquence 3. En cas d'erreur de l'agent, l'ancien planning reste en place
  /// et [erreur] est rempli (alt « pas de réponse »).
  /// Un deuxième appui pendant la génération attend la même semaine : il n'en crée pas une autre.
  Future<PlanningSemaine> genererSemaine(Utilisateur u) =>
      _generation ??= _genererSemaine(u).whenComplete(() => _generation = null);

  Future<PlanningSemaine> _genererSemaine(Utilisateur u) async {
    final p = u.profil;
    if (p == null || !p.estComplet()) throw StateError('Profil incomplet');
    _enCours = true;
    _erreur = null;
    notifyListeners();
    try {
      await _frigo?.pret;
      final menus = await _agent.composerMenus( // 5 : composerMenus(profil)
        p,
        variante: u.plannings.length + _variante++,
        historique: [for (final s in u.plannings) {for (final r in s.repas) r.recette}],
        reserve: _frigo?.reserve(lundiDe(maintenant())) ?? const [],
        premierJour: maintenant().weekday - 1,
      );
      if (menus.length != PlanningSemaine.nombreDeRepas) {
        throw ErreurAgentIA('L’agent IA n’a pas proposé 21 repas.');
      }
      _remplacements = {};
      await _rendreSurs(menus, p); // 10 à 17 : filtre strict et équipement
      final planning = PlanningSemaine( // 18 : créer(dateDebut, cibleKcal, 21 repas)
        dateDebut: lundiDe(maintenant()),
        cibleKcalJour: p.besoinKcal,
        repas: menus,
        catalogue: p.enseigne?.catalogue,
      );
      _calculerDepassement(planning, p); // 19 à 21 : coutEstime(), écart au budget
      u.ajouterPlanning(planning);
      await _auth.enregistrer(u); // 22 : enregistrer(planning)
      await _courses.oublierListe();
      return planning; // 23 : planning
    } on ErreurAgentIA catch (e) {
      _erreur = e.message; // 6 à 8 : échec, bouton « Réessayer », ancien planning conservé
      rethrow;
    } catch (e) {
      _erreur = e is ErreurPlanning ? e.message : 'La génération a échoué. Réessayez.';
      rethrow;
    } finally {
      _enCours = false;
      notifyListeners();
    }
  }

  /// Le profil a changé : la semaine affichée est vérifiée de nouveau avec les nouvelles allergies,
  /// les appareils et le nombre de personnes. Un plat interdit est remplacé. Si aucune recette ne
  /// convient, la semaine est retirée : un plat dangereux ne reste jamais affiché.
  Future<void> reverifier() async {
    final u = _auth.utilisateurCourant;
    final p = u?.profil;
    final ancien = planning;
    _platsRemplaces = 0;
    if (u == null || p == null || ancien == null) return notifyListeners();
    final repas = [
      for (final r in ancien.repas)
        Repas(
            jour: r.jour,
            type: r.type,
            portions: p.nbPersonnes,
            recette: r.recette,
            accompagnement: r.accompagnement,
            part: r.part,
            cuisine: r.cuisine),
    ];
    try {
      final n = await _rendreSurs(repas, p);
      if (ancien.cibleKcalJour != p.besoinKcal) {
        // Nouvel objectif : mêmes plats, mais les assiettes et ce qui les complète suivent les besoins.
        for (var i = 0; i < repas.length; i++) {
          _appliquer(n.ajuster(i, _menus(repas)), repas[i]);
        }
      }
      for (var i = 0; i < repas.length; i++) {
        if (repas[i].recette != ancien.repas[i].recette) _platsRemplaces++;
      }
      final nouveau = PlanningSemaine(
        id: ancien.id,
        dateDebut: ancien.dateDebut,
        dateGeneration: ancien.dateGeneration,
        cibleKcalJour: p.besoinKcal,
        repas: repas,
        catalogue: p.enseigne?.catalogue,
      );
      u.remplacerPlanningCourant(nouveau);
      _erreur = null;
      _calculerDepassement(nouveau, p);
      await _auth.enregistrer(u);
      if (_courses.liste != null) await _courses.genererListe(nouveau);
    } catch (e) {
      _erreur = e is ErreurPlanning ? e.message : 'La semaine n’a pas pu être vérifiée. Préparez-en une nouvelle.';
      _depassement = null;
      u.oublierPlannings();
      await _auth.enregistrer(u);
      await _courses.oublierListe();
    }
    notifyListeners();
  }

  /// Vérifie les 21 repas. Un plat refusé est remplacé par le plat sûr qui va le mieux à cette place ;
  /// un complément refusé est changé aussi. Renvoie le nutritionniste, qui ne connaît que des recettes sûres.
  Future<Nutritionniste> _rendreSurs(List<Repas> repas, ProfilNutritionnel p) async {
    final n = await _preparer(p);
    for (final (i, r) in repas.indexed) {
      final raison = await raisonDuRefus(r.recette, p); // 10 à 17 : allergènes, exclusions, régime, appareils
      final complement = r.accompagnement;
      if (raison != null) {
        _remplacements.putIfAbsent(r, () => raison);
        final choix = n.remplacants(i, _menus(repas), 1).firstOrNull; // 12-13
        if (choix == null) {
          throw ErreurPlanning('Aucune recette compatible pour le ${r.type.libelle.toLowerCase()}. '
              'Assouplissez vos contraintes dans le profil.');
        }
        r.changerRecette(choix);
        _appliquer(n.ajuster(i, _menus(repas)), r);
      } else if (complement != null && await raisonDuRefus(complement, p) != null) {
        r.changerAccompagnement(null);
        _appliquer(n.ajuster(i, _menus(repas)), r);
      }
      r.ajouterAdaptations(await adaptationsPour(r.recette, p));
    }
    return n;
  }

  Nutritionniste? _nutritionniste;

  Future<Nutritionniste> _preparer(ProfilNutritionnel p) async {
    final lundi = planning?.dateDebut ?? lundiDe(maintenant());
    final ecart = jourSeul(maintenant()).difference(lundi).inDays;
    return _nutritionniste = Nutritionniste(
      p,
      await recettesSures(p),
      servie: (r, t) => _referentiel.typesDe(r).contains(t),
      catalogue: p.enseigne?.catalogue,
      reserve: _frigo?.reserve(lundi) ?? const [],
      premierJour: ecart.clamp(0, 7),
    );
  }

  static List<Menu> _menus(List<Repas> repas) =>
      [for (final r in repas) Menu(r.recette, complement: r.accompagnement, part: r.part)];

  static void _appliquer(Menu m, Repas r) => r
    ..changerAccompagnement(m.complement)
    ..part = m.part;

  /// Recettes que ce profil peut manger et cuisiner (filtre « Sûres pour nous », compteur du questionnaire).
  Future<List<Recette>> recettesSures(ProfilNutritionnel p) async => [
        for (final r in _referentiel.recettes)
          if (await _verifierRecette(r, p)) r,
      ];

  /// Opération privée : seul ServicePlanning décide qu'une recette est sûre pour l'utilisateur
  /// (allergènes, aliments exclus, régime, appareils remplaçables).
  Future<bool> _verifierRecette(Recette r, ProfilNutritionnel p) async => await raisonDuRefus(r, p) == null;

  /// Pourquoi cette recette est refusée pour ce profil ; null si elle est sûre.
  Future<String?> raisonDuRefus(Recette r, ProfilNutritionnel p) async {
    if (r.aVerifier && p.allergies.isNotEmpty) return 'Allergènes pas encore vérifiés';
    for (final l in r.lignes) {
      final a = l.ingredient.allergenes.where(p.allergies.contains).firstOrNull;
      if (a != null) return 'Allergie : ${a.libelle.toLowerCase()}';
    }
    final exclu = r.lignes.where((l) => p.exclus.contains(l.ingredient)).firstOrNull;
    if (exclu != null) return 'Aliment exclu : ${exclu.ingredient.nom.toLowerCase()}';
    if (!r.convientAuRegime(p.regime)) return 'Régime ${p.regime.libelle.toLowerCase()}';
    final manquants = r.equipementsManquants(p.equipements);
    if (manquants.isEmpty) return null;
    final methodes = (await _agent.adapterRecette(r, manquants)).where((a) => a.type == TypeAdaptation.equipement);
    // Un appareil manque et aucune méthode ne le remplace : la recette est retirée.
    return methodes.length >= manquants.length ? null : 'Il faut : ${manquants.map((e) => e.type.nomCourt).join(', ')}';
  }

  /// Ce qui change dans la recette pour cette cuisine (« Sans mixeur », ingrédient local).
  Future<List<Adaptation>> adaptationsPour(Recette r, ProfilNutritionnel p) =>
      _agent.adapterRecette(r, r.equipementsManquants(p.equipements));

  /// Séquence 4, messages 2 à 6 : les 3 plats sûrs qui vont le mieux à cette place de la semaine
  /// (besoins du jour, pays, variété), différents des autres repas du même jour.
  Future<List<Recette>> proposerRemplacements(Repas repas) async {
    final p = _auth.utilisateurCourant!.profil!;
    final planning = this.planning!;
    final n = await _preparer(p);
    final memeJour = {for (final x in planning.repasDuJour(repas.jour)) x.recette};
    final proposes = n.remplacants(planning.repas.indexOf(repas), _menus(planning.repas), 6);
    return [for (final r in proposes) if (!memeJour.contains(r)) r].take(3).toList(); // 6 : 3 recettes compatibles
  }

  /// Le repas tel qu'il serait avec [recette] : son complément et la taille de l'assiette.
  Menu _menuAvec(Nutritionniste n, PlanningSemaine planning, Repas repas, Recette recette) {
    final i = planning.repas.indexOf(repas);
    return n.ajuster(i, _menus(planning.repas)..[i] = Menu(recette));
  }

  /// Écart de prix du panier de la semaine si [recette] remplace le repas.
  double ecartDePrix(Repas repas, Recette recette) {
    final planning = this.planning!;
    final copie = PlanningSemaine.depuisJson(planning.versJson(), _referentiel, catalogue: planning.catalogue);
    final r = copie.repasDe(repas.jour, repas.type);
    copie.remplacerRepas(r, recette);
    if (_nutritionniste case final n?) _appliquer(_menuAvec(n, planning, repas, recette), r);
    return ((copie.coutEstime() - planning.coutEstime()) * 1000).round() / 1000;
  }

  /// Séquence 4, messages 9 à 15 : remplace le repas, recalcule le coût et,
  /// si la liste de courses existe déjà, la génère de nouveau.
  Future<void> remplacer(Repas repas, Recette choix) async {
    final u = _auth.utilisateurCourant!;
    final p = u.profil!;
    final planning = this.planning!;
    final menu = _menuAvec(_nutritionniste ?? await _preparer(p), planning, repas, choix);
    // Le goût s'apprend : un plat écarté revient moins souvent, sauf s'il a un cœur.
    if (p.gouts[repas.recette.id] != 1) p.noterGout(repas.recette.id, -1);
    if (p.gouts[choix.id] == -1) p.noterGout(choix.id, 0);
    planning.remplacerRepas(repas, choix); // 10-11 : remplacerRepas → changerRecette
    _appliquer(menu, repas);
    repas.ajouterAdaptations(await _agent.adapterRecette(choix, choix.equipementsManquants(p.equipements)));
    _calculerDepassement(planning, p); // 12-13 : coutEstime()
    await _auth.enregistrer(u);
    if (_courses.liste != null) await _courses.genererListe(planning); // 14 : generer(planning)
    notifyListeners();
  }

  void _calculerDepassement(PlanningSemaine planning, ProfilNutritionnel p) {
    final cout = planning.coutEstime();
    final budget = p.budgetHebdoDT ?? 0;
    if (cout <= budget) {
      _depassement = null;
      return;
    }
    final catalogue = planning.catalogue;
    final tries = [...planning.repas]
      ..sort((a, b) => coutRepas(b, catalogue).compareTo(coutRepas(a, catalogue)));
    final plusChers = <Repas>[];
    for (final r in tries) {
      if (plusChers.every((x) => x.recette != r.recette)) plusChers.add(r);
      if (plusChers.length == 3) break;
    }
    _depassement = Depassement(ecart: ((cout - budget) * 1000).round() / 1000, plusChers: plusChers);
  }

  /// Le plat de ce repas est cuisiné : il n'est plus à acheter (ses ingrédients sont sortis du frigo).
  Future<void> marquerCuisine(Repas repas) async {
    final u = _auth.utilisateurCourant;
    if (u == null || repas.cuisine) return;
    repas.cuisine = true;
    await _auth.enregistrer(u);
    final p = planning;
    if (_courses.liste != null && p != null) await _courses.genererListe(p);
    notifyListeners();
  }

  /// Le cœur d'une recette : aimée, elle revient plus souvent dans les semaines suivantes.
  Future<void> aimer(Recette r, {required bool aimee}) async {
    final u = _auth.utilisateurCourant;
    u?.profil?.noterGout(r.id, aimee ? 1 : 0);
    if (u != null) await _auth.enregistrer(u);
    notifyListeners();
  }

  /// Recalcule l'écart au budget du planning courant (au démarrage, après un changement de profil).
  void actualiser() {
    final p = _auth.utilisateurCourant?.profil;
    final planning = this.planning;
    if (p != null && planning != null) _calculerDepassement(planning, p);
    notifyListeners();
  }

  /// Coût d'un repas au prorata des produits utilisés (pour classer les repas les plus chers).
  static double coutRepas(Repas repas, Catalogue? catalogue) {
    if (catalogue == null) return 0;
    var total = 0.0;
    for (final recette in repas.recettes) {
      final facteur = repas.portions * repas.part / recette.portions;
      for (final l in recette.lignes) {
        final produit = catalogue.rechercherProduit(l.ingredient);
        total += produit == null
            ? l.ingredient.prixReference(l.quantite * facteur, l.unite) ?? 0
            : l.ingredient.convertir(l.quantite * facteur, l.unite, produit.contenu.unite) * produit.prixDT / produit.contenu.quantite;
      }
    }
    return total;
  }
}

/// Le panier dépasse le budget : de combien, et quels repas coûtent le plus.
class Depassement {
  Depassement({required this.ecart, required this.plusChers});
  final double ecart;
  final List<Repas> plusChers;
}

class ErreurPlanning implements Exception {
  ErreurPlanning(this.message);
  final String message;

  @override
  String toString() => message;
}
