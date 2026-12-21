import 'package:flutter/services.dart' show AssetBundle;

import 'donnees/base_de_donnees.dart';
import 'donnees/depot_donnees.dart';
import 'donnees/source_donnees.dart';
import 'externes/agent_ia.dart';
import 'externes/agent_ia_gemini.dart';
import 'externes/agent_ia_local.dart';
import 'externes/identite.dart';
import 'externes/outil_collecte.dart';
import 'externes/service_livraison_enseigne.dart';
import 'modeles/catalogue.dart';
import 'services/service_authentification.dart';
import 'services/service_courses.dart';
import 'services/service_frigo.dart';
import 'services/service_planning.dart';
import 'services/service_profil.dart';

/// Assemble l'application : données de démonstration, base locale, systèmes externes
/// et les 5 contrôleurs. Utilisé par main.dart et par les tests (base en mémoire).
class Dependances {
  Dependances._({
    required this.depot,
    required this.base,
    required this.agent,
    required this.auth,
    required this.profil,
    required this.planning,
    required this.courses,
    required this.frigo,
    required bool introVue,
  }) : _introVue = introVue;

  final DepotDonnees depot;
  final BaseDeDonnees base;
  final AgentIA agent;
  final ServiceAuthentification auth;
  final ServiceProfil profil;
  final ServicePlanning planning;
  final ServiceCourses courses;
  final ServiceFrigo frigo;

  /// L'introduction (écran 00) ne s'affiche qu'au premier lancement.
  bool get introVue => _introVue;
  bool _introVue;
  static const _cleIntro = 'intro-vue';

  Future<void> marquerIntroVue() async {
    _introVue = true;
    await base.definirReglage(_cleIntro, 'oui');
  }

  static Future<Dependances> creer({
    required BaseDeDonnees base,
    AgentIA? agent,
    Identite? identite,
    AssetBundle? bundle,
    SourceDonnees? source,
    DemandeIA? ia,
    bool collecter = true,
  }) async {
    final depot = await DepotDonnees.charger(bundle: bundle, source: source);

    // Catalogues mis à jour lors d'une collecte précédente.
    for (final e in depot.enseignes) {
      final j = await base.lire(BaseDeDonnees.catalogues, e.id);
      if (j != null) e.catalogue.restaurer(Catalogue.depuisJson(j, depot));
    }
    // Séquence 7 : mise à jour des catalogues, au plus une fois par jour.
    if (collecter) {
      await mettreAJourLesCatalogues(
        outil: OutilCollecteLocal(depot, bundle: bundle),
        enseignes: depot.enseignes,
        base: base,
      );
    }

    final auth = ServiceAuthentification(base, depot, identite ?? IdentiteMemoire());
    final livraison = ServiceLivraisonEnseigneLocal(
      () => auth.utilisateurCourant?.profil?.enseigne?.siteWeb ?? depot.enseignes.first.siteWeb,
    );
    final frigo = ServiceFrigo(base, auth, depot);
    final courses = ServiceCourses(base, auth, livraison, depot, frigo: frigo);
    // Agent IA : Gemini gratuit (Firebase AI Logic) ; sans lui, l'agent local.
    final agentIA = agent ?? (ia != null ? AgentIAGemini(depot, ia) : AgentIALocal(depot));
    final planning = ServicePlanning(agentIA, auth, courses, depot, frigo: frigo);
    final profil = ServiceProfil(auth, depot)..apresEnregistrement = planning.reverifier;

    final u = await auth.restaurerSession();
    await frigo.pret;
    final courant = u?.planningCourant;
    if (courant != null) {
      await courses.restaurer(courant);
      await planning.reverifier(); // une semaine enregistrée avant doit encore être sûre
    }

    return Dependances._(
      depot: depot,
      base: base,
      agent: agentIA,
      auth: auth,
      profil: profil,
      planning: planning,
      courses: courses,
      frigo: frigo,
      introVue: await base.reglage(_cleIntro) != null,
    );
  }
}
