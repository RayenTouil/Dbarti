import '../modeles/enumerations.dart';
import '../modeles/profil_nutritionnel.dart';
import '../modeles/repas.dart';
import '../outils/horloge.dart';
import 'agent_ia_local.dart';

/// Appel d'une fonction du serveur (Cloud Functions) : nom, données → réponse.
typedef AppelServeur = Future<Map<String, dynamic>> Function(String fonction, Map<String, dynamic> donnees);

/// Agent IA du serveur : la fonction `composerSemaine` lit le profil enregistré du compte,
/// enlève les recettes interdites, puis demande à Claude de choisir 21 repas parmi les
/// recettes sûres. La clé de Claude reste sur le serveur, jamais dans l'application.
///
/// Si le serveur ne répond pas, la semaine est composée par l'agent local (« sans IA »).
/// Dans les deux cas, ServicePlanning vérifie encore chaque recette.
class AgentIAServeur extends AgentIALocal {
  AgentIAServeur(super.depot, this._appeler);

  final AppelServeur _appeler;

  @override
  Future<List<Repas>> composerMenus(ProfilNutritionnel p, {int variante = 0}) async {
    try {
      final r = await _appeler('composerSemaine', {'variante': variante}).timeout(const Duration(seconds: 70));
      final repas = _lire(r, p);
      secours = false;
      return repas;
    } catch (_) {
      secours = true;
      return super.composerMenus(p, variante: variante);
    }
  }

  List<Repas> _lire(Map<String, dynamic> r, ProfilNutritionnel p) {
    final lundi = lundiDe(maintenant());
    final liste = r['repas'] as List;
    if (liste.length != 21) throw const FormatException('21 repas attendus');
    return [
      for (final x in liste.cast<Map<String, dynamic>>())
        Repas(
          jour: lundi.add(Duration(days: x['jour'] as int)),
          type: enumDepuisNom(TypeRepas.values, x['type'] as String),
          portions: p.nbPersonnes,
          recette: depot.recette(x['recette'] as String), // une recette inconnue : agent local
        ),
    ];
  }
}
