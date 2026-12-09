import 'package:flutter/foundation.dart';

import 'accompagnement.dart';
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
import 'service_authentification.dart';
import 'service_courses.dart';

/// «contrôleur» ServicePlanning — cas « Générer le planning » (séquence 3) et
/// « Remplacer un repas » (séquence 4). Il utilise l'agent IA, mais c'est lui seul
/// qui décide qu'une recette est sûre : « l'IA propose, le code vérifie ».
class ServicePlanning extends ChangeNotifier {
  ServicePlanning(this._agent, this._auth, this._courses, this._referentiel);

  final AgentIA _agent;
  final ServiceAuthentification _auth;
  final ServiceCourses _courses;
  final Referentiel _referentiel;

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
      final menus = await _agent.composerMenus(p, variante: _variante++); // 5 : composerMenus(profil)
      if (menus.length != PlanningSemaine.nombreDeRepas) {
        throw ErreurAgentIA('L’agent IA n’a pas proposé 21 repas.');
      }
      _remplacements = {};
      for (final repas in menus) {
        await _rendreSur(repas, p, menus); // 10 à 17 : filtre strict et équipement
      }
      await _completer(menus, p); // un plat léger reçoit son accompagnement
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
      for (final r in ancien.repas) Repas(jour: r.jour, type: r.type, portions: p.nbPersonnes, recette: r.recette),
    ];
    try {
      for (final r in repas) {
        await _rendreSur(r, p, repas);
      }
      await _completer(repas, p);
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

  /// Vérifie un repas proposé par l'agent ; le remplace tant qu'il n'est pas sûr.
  Future<void> _rendreSur(Repas repas, ProfilNutritionnel p, List<Repas> menus) async {
    final essayees = <Recette>{};
    while (true) {
      final r = repas.recette;
      essayees.add(r);
      final raison = await raisonDuRefus(r, p); // 10 à 17 : allergènes, exclusions, régime, appareils
      if (raison == null) {
        repas.ajouterAdaptations(await adaptationsPour(r, p));
        return;
      }
      _remplacements.putIfAbsent(repas, () => raison);
      final memeJour = {
        for (final x in menus)
          if (!identical(x, repas) && memeJourQue(x, repas)) x.recette,
      };
      // D'abord un plat pas encore servi deux fois cette semaine, sinon n'importe lequel de sûr.
      final fois = <Recette, int>{};
      for (final x in menus) {
        if (!identical(x, repas)) fois[x.recette] = (fois[x.recette] ?? 0) + 1;
      }
      final tropVus = {for (final e in fois.entries) if (e.value >= 2) e.key};
      final remplacante = await _premiereCompatible(repas, p, {...essayees, ...memeJour, ...tropVus}) ??
          await _premiereCompatible(repas, p, {...essayees, ...memeJour}); // 12-13
      if (remplacante == null) {
        throw ErreurPlanning('Aucune recette compatible pour le ${repas.type.libelle.toLowerCase()}. '
            'Assouplissez vos contraintes dans le profil.');
      }
      repas.changerRecette(remplacante);
    }
  }

  /// Accompagnements et entrées que ce profil peut manger et cuisiner sans adaptation.
  Future<List<Recette>> _accompagnementsSurs(ProfilNutritionnel p) async => _accompagnements = [
        for (final r in _referentiel.recettes)
          if ((r.role == RoleRecette.accompagnement || r.role == RoleRecette.entree) &&
              r.equipementsManquants(p.equipements).isEmpty &&
              await _verifierRecette(r, p))
            r,
      ];
  List<Recette> _accompagnements = const [];

  /// Ajoute un accompagnement aux plats qui ne suffisent pas pour le repas, en variant dans la semaine.
  Future<void> _completer(List<Repas> menus, ProfilNutritionnel p) async {
    final surs = await _accompagnementsSurs(p);
    final pris = <Recette>{};
    for (final r in menus) {
      final a = choisirAccompagnement(r.recette, r.type, p.besoinKcal, surs, dejaPris: pris);
      r.changerAccompagnement(a);
      if (a != null) pris.add(a);
    }
  }

  /// Demande des recettes à l'agent (1, puis 5, puis 25) et garde la première qui est sûre.
  Future<Recette?> _premiereCompatible(Repas repas, ProfilNutritionnel p, Set<Recette> exclues) async {
    for (final n in [1, 5, 25]) {
      for (final r in await _agent.proposerRecettes(repas, n)) {
        if (exclues.contains(r)) continue;
        if (await _verifierRecette(r, p)) return r;
        exclues.add(r);
      }
    }
    return null;
  }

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

  /// Séquence 4, messages 2 à 6 : l'agent propose 5 recettes, le service en garde 3 compatibles
  /// (et différentes des autres repas du même jour).
  Future<List<Recette>> proposerRemplacements(Repas repas) async {
    final p = _auth.utilisateurCourant!.profil!;
    final planning = this.planning!;
    final memeJour = {for (final x in planning.repasDuJour(repas.jour)) x.recette};
    final gardees = <Recette>[];
    final vues = <Recette>{...memeJour};
    for (final n in [5, 25]) {
      for (final r in await _agent.proposerRecettes(repas, n)) { // 3-4
        if (gardees.length == 3) break;
        if (!vues.add(r)) continue;
        if (await _verifierRecette(r, p)) gardees.add(r); // 5 : verifierRecette(recette, profil)
      }
      if (gardees.length == 3) break;
    }
    return gardees; // 6 : 3 recettes compatibles
  }

  /// Écart de prix du panier de la semaine si [recette] remplace le repas.
  double ecartDePrix(Repas repas, Recette recette) {
    final planning = this.planning!;
    final copie = PlanningSemaine.depuisJson(planning.versJson(), _referentiel, catalogue: planning.catalogue);
    final r = copie.repasDe(repas.jour, repas.type);
    copie.remplacerRepas(r, recette);
    final p = _auth.utilisateurCourant?.profil;
    if (p != null) r.changerAccompagnement(choisirAccompagnement(recette, r.type, p.besoinKcal, _accompagnements));
    return ((copie.coutEstime() - planning.coutEstime()) * 1000).round() / 1000;
  }

  /// Séquence 4, messages 9 à 15 : remplace le repas, recalcule le coût et,
  /// si la liste de courses existe déjà, la génère de nouveau.
  Future<void> remplacer(Repas repas, Recette choix) async {
    final u = _auth.utilisateurCourant!;
    final p = u.profil!;
    final planning = this.planning!;
    planning.remplacerRepas(repas, choix); // 10-11 : remplacerRepas → changerRecette
    final pris = {for (final r in planning.repas) ?r.accompagnement};
    repas.changerAccompagnement(
        choisirAccompagnement(choix, repas.type, p.besoinKcal, await _accompagnementsSurs(p), dejaPris: pris));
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
      final facteur = repas.portions / recette.portions;
      for (final l in recette.lignes) {
        final produit = catalogue.rechercherProduit(l.ingredient);
        total += produit == null
            ? l.ingredient.prixReference(l.quantite * facteur, l.unite) ?? 0
            : l.quantite * facteur * produit.prixDT / produit.contenu.quantite;
      }
    }
    return total;
  }
}

bool memeJourQue(Repas a, Repas b) => memeJour(a.jour, b.jour);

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
