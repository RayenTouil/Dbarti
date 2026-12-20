import '../outils/horloge.dart';
import '../outils/securite.dart' show nouvelIdentifiant;
import '../outils/validation.dart';
import 'planning_semaine.dart';
import 'profil_nutritionnel.dart';
import 'referentiel.dart';

/// Utilisateur — le compte. Le mot de passe est confié au service d'identité (Firebase) :
/// il n'est jamais enregistré avec le compte.
/// Compositions : « possède » 1 ◆— 0..1 ProfilNutritionnel ; « génère » 1 ◆— 0..* PlanningSemaine.
class Utilisateur {
  Utilisateur({required bool consentementSante, String? id})
      : _id = id ?? nouvelIdentifiant(),
        _consentementSante = consentementSante;

  final String _id;
  String _nomComplet = '';
  String _email = '';
  DateTime _dateInscription = maintenant();
  final bool _consentementSante;
  ProfilNutritionnel? _profil;
  final List<PlanningSemaine> _plannings = [];
  bool _connecte = false;

  String get id => _id;
  String get nomComplet => _nomComplet;
  String get email => _email;
  DateTime get dateInscription => _dateInscription;
  bool get consentementSante => _consentementSante;
  ProfilNutritionnel? get profil => _profil;
  List<PlanningSemaine> get plannings => List.unmodifiable(_plannings);
  bool get connecte => _connecte;

  /// Le profil n'existe qu'à la fin du questionnaire (multiplicité 0..1).
  set profil(ProfilNutritionnel? p) => _profil = p;

  /// Le planning le plus récent, ou null.
  PlanningSemaine? get planningCourant => _plannings.isEmpty ? null : _plannings.last;

  /// Ajoute un planning généré. On garde les quatre derniers : la nouvelle semaine évite leurs plats.
  void ajouterPlanning(PlanningSemaine p) {
    _plannings.add(p);
    while (_plannings.length > 4) {
      _plannings.removeAt(0);
    }
  }

  /// Remplace le planning courant par sa version revérifiée (même identifiant).
  void remplacerPlanningCourant(PlanningSemaine p) {
    if (_plannings.isNotEmpty) _plannings.removeLast();
    _plannings.add(p);
  }

  /// Plus aucun planning n'est sûr pour ce profil : rien ne doit rester affiché.
  void oublierPlannings() => _plannings.clear();

  /// Remplit le compte. Faux si le nom, l'e-mail ou le mot de passe ne respecte pas les règles.
  /// Le mot de passe est seulement vérifié ici ; il n'est pas gardé.
  bool creerCompte(String nom, String email, String motDePasse) {
    if (erreurNom(nom) != null || erreurEmail(email) != null || erreurMotDePasse(motDePasse) != null) {
      return false;
    }
    if (!_consentementSante) return false;
    remplir(nom, email);
    _dateInscription = maintenant();
    return true;
  }

  /// Nom et adresse, sans vérification (compte retrouvé sans ses données).
  void remplir(String nom, String email) {
    _nomComplet = nom.trim();
    _email = email.trim().toLowerCase();
  }

  /// Le service d'identité a accepté l'e-mail et le mot de passe.
  void seConnecter() => _connecte = true;

  void seDeconnecter() => _connecte = false;

  /// Supprime les données possédées par le compte (profil et plannings).
  /// La suppression dans la base est faite par le service.
  void supprimerCompte() {
    _profil = null;
    _plannings.clear();
    _connecte = false;
  }

  factory Utilisateur.depuisJson(Map<String, dynamic> j, Referentiel r) {
    final u = Utilisateur(consentementSante: j['consentementSante'] as bool, id: j['id'] as String)
      .._nomComplet = j['nomComplet'] as String
      .._email = j['email'] as String
      .._dateInscription = DateTime.parse(j['dateInscription'] as String)
      .._profil = j['profil'] == null
          ? null
          : ProfilNutritionnel.depuisJson(j['profil'] as Map<String, dynamic>, r);
    return u;
  }

  /// Les plannings sont enregistrés à part (boîte « plannings »).
  Map<String, dynamic> versJson() => {
        'id': _id,
        'nomComplet': _nomComplet,
        'email': _email,
        'dateInscription': _dateInscription.toIso8601String(),
        'consentementSante': _consentementSante,
        'profil': _profil?.versJson(),
      };

  /// Remet les plannings relus depuis la base.
  void restaurerPlannings(List<PlanningSemaine> plannings) {
    _plannings
      ..clear()
      ..addAll(plannings);
  }
}
