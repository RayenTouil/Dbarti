import '../outils/securite.dart';

/// «système externe» Identité — les comptes (e-mail et mot de passe).
/// Dans l'application : Firebase Authentication. Le mot de passe ne passe jamais par la base.
abstract class Identite {
  /// Identifiant du compte connecté sur ce téléphone, ou null.
  String? get uidCourant;

  /// Crée le compte et le connecte. Lève [ErreurIdentite] si l'adresse est déjà prise.
  Future<String> creerCompte(String email, String motDePasse);

  /// Identifiant du compte, ou null si l'e-mail ou le mot de passe est faux.
  Future<String?> connecter(String email, String motDePasse);

  Future<void> deconnecter();

  /// Envoie un lien de nouveau mot de passe. Ne dit jamais si l'adresse a un compte.
  Future<void> envoyerLienMotDePasse(String email);

  /// Supprime le compte connecté.
  Future<void> supprimerCompte();
}

/// Erreur affichable telle quelle.
class ErreurIdentite implements Exception {
  ErreurIdentite(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Comptes gardés en mémoire, pour les tests et la démonstration hors ligne.
/// Comme un vrai service, il ne garde que l'empreinte salée du mot de passe.
class IdentiteMemoire implements Identite {
  final Map<String, String> _uids = {}; // e-mail → uid
  final Map<String, String> empreintes = {}; // uid → empreinte PBKDF2
  final List<String> liensEnvoyes = [];
  String? _courant;

  @override
  String? get uidCourant => _courant;

  @override
  Future<String> creerCompte(String email, String motDePasse) async {
    if (_uids.containsKey(email)) {
      throw ErreurIdentite('Un compte existe déjà avec cette adresse. Connectez-vous.');
    }
    final uid = nouvelIdentifiant();
    _uids[email] = uid;
    empreintes[uid] = hacherMotDePasse(motDePasse);
    return _courant = uid;
  }

  @override
  Future<String?> connecter(String email, String motDePasse) async {
    final uid = _uids[email];
    if (uid == null || !verifierMotDePasse(motDePasse, empreintes[uid]!)) return null;
    return _courant = uid;
  }

  @override
  Future<void> deconnecter() async => _courant = null;

  @override
  Future<void> envoyerLienMotDePasse(String email) async {
    if (_uids.containsKey(email)) liensEnvoyes.add(email);
  }

  @override
  Future<void> supprimerCompte() async {
    final uid = _courant;
    if (uid == null) return;
    _uids.removeWhere((_, v) => v == uid);
    empreintes.remove(uid);
    _courant = null;
  }
}
