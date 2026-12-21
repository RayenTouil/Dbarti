import '../modeles/adaptation.dart';
import '../modeles/equipement.dart';
import '../modeles/profil_nutritionnel.dart';
import '../modeles/recette.dart';
import '../modeles/repas.dart';
import '../services/nutritionniste.dart' show Reserve;

/// «système externe» AgentIA — compose les menus, adapte les recettes.
///
/// Principe de Dbarti : « l'IA propose, le code vérifie ». Même si l'agent évite
/// déjà les allergies, ServicePlanning vérifie chaque plat après lui, dans le code.
abstract class AgentIA {
  /// 21 repas (7 jours × 3) à partir du profil (séquence 3, message 5).
  /// [variante] change à chaque « Refaire la semaine » ; [historique] : les plats des semaines
  /// précédentes, de la plus ancienne à la plus récente, à ne pas resservir tout de suite.
  /// [reserve] : ce qui attend dans le frigo, à placer avant sa date ; [premierJour] : premier jour
  /// de la semaine qui peut encore l'utiliser (aujourd'hui).
  Future<List<Repas>> composerMenus(ProfilNutritionnel p,
      {int variante = 0, List<Set<Recette>> historique = const [], List<Reserve> reserve = const [], int premierJour = 0});

  /// Vrai si la dernière semaine a été composée sans l'IA (serveur injoignable).
  bool get secours => false;

  /// Méthodes de remplacement pour les appareils manquants, et ingrédients locaux.
  /// Un appareil manquant sans méthode n'a pas d'adaptation : la recette sera retirée.
  Future<List<Adaptation>> adapterRecette(Recette r, List<Equipement> manquants);
}

/// Erreur de l'agent (pas de réponse, connexion perdue…) : l'écran propose « Réessayer ».
class ErreurAgentIA implements Exception {
  ErreurAgentIA(this.message);
  final String message;

  @override
  String toString() => message;
}
