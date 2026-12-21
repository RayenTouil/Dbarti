import 'package:flutter/foundation.dart';

import '../donnees/base_de_donnees.dart';
import '../externes/identite.dart';
import '../modeles/catalogue.dart';
import '../modeles/planning_semaine.dart';
import '../modeles/referentiel.dart';
import '../modeles/utilisateur.dart';
import '../outils/validation.dart';

/// «contrôleur» ServiceAuthentification — cas « Créer un compte » et « S'authentifier » (séquence 1).
/// Le mot de passe est confié au service d'identité (Firebase) ; la base ne garde que le compte et le profil.
class ServiceAuthentification extends ChangeNotifier {
  ServiceAuthentification(this._base, this._referentiel, this._identite);

  final BaseDeDonnees _base;
  final Referentiel _referentiel;
  final Identite _identite;
  Utilisateur? _courant;

  Utilisateur? get utilisateurCourant => _courant;

  /// Crée le compte (écran 02). Lève [ErreurAuthentification] si l'adresse est déjà utilisée
  /// ou si les règles ne sont pas respectées.
  Future<Utilisateur> inscrire(String nom, String email, String motDePasse, bool consentement) async {
    if (!consentement) {
      throw ErreurAuthentification('Cochez la case pour accepter l’utilisation de vos données de santé.');
    }
    final adresse = _normaliser(email);
    final verifie = Utilisateur(consentementSante: true);
    if (!verifie.creerCompte(nom, adresse, motDePasse)) {
      throw ErreurAuthentification('Vérifiez votre nom, votre adresse e-mail et votre mot de passe.');
    }
    final uid = await _appeler(() => _identite.creerCompte(adresse, motDePasse));
    final u = Utilisateur(consentementSante: true, id: uid)..creerCompte(nom, adresse, motDePasse);
    u.seConnecter();
    await enregistrer(u);
    _courant = u;
    notifyListeners();
    return u;
  }

  /// Séquence 1, messages 5 à 13. Renvoie null si les identifiants sont incorrects.
  Future<Utilisateur?> connecter(String email, String motDePasse) async {
    final uid = await _appeler(() => _identite.connecter(_normaliser(email), motDePasse));
    if (uid == null) return null; // 13 : « E-mail ou mot de passe incorrect »
    // Compte connu de l'identité mais sans données (supprimées) : il refait le questionnaire.
    final adresse = _normaliser(email);
    final u = await _charger(uid) ?? (Utilisateur(consentementSante: true, id: uid)..remplir(adresse.split('@').first, adresse));
    u.seConnecter();
    _courant = u;
    notifyListeners();
    return u; // 10 : utilisateur (et profilComplet via u.profil?.estComplet())
  }

  /// Au démarrage : reprend le compte resté connecté sur ce téléphone.
  Future<Utilisateur?> restaurerSession() async {
    final uid = _identite.uidCourant;
    if (uid == null) return null;
    _courant = await _charger(uid);
    _courant?.seConnecter();
    notifyListeners();
    return _courant;
  }

  /// « Mot de passe oublié » : envoie un lien, sans dire si l'adresse a un compte.
  Future<void> reinitialiserMotDePasse(String email) async {
    final adresse = _normaliser(email);
    final erreur = erreurEmail(adresse);
    if (erreur != null) throw ErreurAuthentification(erreur);
    await _appeler(() => _identite.envoyerLienMotDePasse(adresse));
  }

  void seDeconnecter() {
    _courant?.seDeconnecter();
    _courant = null;
    _identite.deconnecter();
    notifyListeners();
  }

  /// Supprime le compte et toutes ses données : profil, plannings, liste, achats et frigo.
  Future<void> supprimerCompte() async {
    final u = _courant;
    if (u == null) return;
    for (final boite in [BaseDeDonnees.plannings, BaseDeDonnees.listes, BaseDeDonnees.achats, BaseDeDonnees.frigo, BaseDeDonnees.utilisateurs]) {
      await _base.supprimer(boite, u.id);
    }
    await _appeler(_identite.supprimerCompte);
    u.supprimerCompte();
    _courant = null;
    notifyListeners();
  }

  /// Enregistre le compte, son profil et ses plannings.
  Future<void> enregistrer(Utilisateur u) async {
    await _base.enregistrer(BaseDeDonnees.utilisateurs, u.id, u.versJson());
    await _base.enregistrer(BaseDeDonnees.plannings, u.id, {
      'plannings': [for (final p in u.plannings) p.versJson()],
    });
    notifyListeners();
  }

  Future<Utilisateur?> _charger(String uid) async {
    final j = await _base.lire(BaseDeDonnees.utilisateurs, uid);
    if (j == null) return null;
    final u = Utilisateur.depuisJson(j, _referentiel);
    final p = await _base.lire(BaseDeDonnees.plannings, uid);
    final Catalogue? catalogue = u.profil?.enseigne?.catalogue;
    final plannings = <PlanningSemaine>[];
    for (final x in (p?['plannings'] as List?) ?? const []) {
      try {
        plannings.add(PlanningSemaine.depuisJson(x as Map<String, dynamic>, _referentiel, catalogue: catalogue));
      } on ArgumentError {
        // Une recette retirée de la base : ce planning ne peut plus être relu.
      }
    }
    u.restaurerPlannings(plannings);
    return u;
  }

  static String _normaliser(String email) => email.trim().toLowerCase();

  static Future<T> _appeler<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on ErreurIdentite catch (e) {
      throw ErreurAuthentification(e.message);
    }
  }
}

class ErreurAuthentification implements Exception {
  ErreurAuthentification(this.message);
  final String message;

  @override
  String toString() => message;
}
