import '../donnees/depot_donnees.dart';
import '../modeles/adaptation.dart';
import '../modeles/enumerations.dart';
import '../modeles/equipement.dart';
import '../modeles/profil_nutritionnel.dart';
import '../modeles/recette.dart';
import '../modeles/repas.dart';
import '../outils/horloge.dart';
import '../services/nutritionniste.dart';
import 'agent_ia.dart';

/// Agent par défaut : hors ligne, sans clé. Le [Nutritionniste] compose la semaine avec toutes les
/// recettes de la base. Les méthodes de remplacement d'un appareil et les ingrédients locaux viennent
/// de assets/donnees/agent_ia.json et des recettes en ligne.
class AgentIALocal implements AgentIA {
  AgentIALocal(this._depot);

  final DepotDonnees _depot;

  /// Les recettes et ingrédients où l'agent choisit.
  DepotDonnees get depot => _depot;

  Map<String, dynamic> get _savoir => _depot.connaissancesAgent;

  @override
  bool secours = false;

  /// Les recettes que ce profil peut manger et cuisiner.
  List<Recette> candidates(ProfilNutritionnel p) => [
        for (final r in depot.recettes)
          if (!r.contientAllergene(p.allergies) &&
              !r.contientIngredient(p.exclus) &&
              r.convientAuRegime(p.regime) &&
              !(r.aVerifier && p.allergies.isNotEmpty) &&
              r.equipementsManquants(p.equipements).every((e) => _methodes(r).containsKey(e.type.name)))
            r,
      ];

  Map<String, dynamic> _methodes(Recette r) =>
      (_savoir['methodes'] as Map<String, dynamic>)[r.id] as Map<String, dynamic>? ?? const {};

  Nutritionniste nutritionniste(ProfilNutritionnel p, int variante, List<Set<Recette>> historique,
          {List<Reserve> reserve = const [], int premierJour = 0}) =>
      Nutritionniste(
        p,
        candidates(p),
        servie: (r, t) => depot.typesDe(r).contains(t),
        historique: historique,
        catalogue: p.enseigne?.catalogue,
        graine: Object.hash(variante, lundiDe(maintenant()).millisecondsSinceEpoch ~/ 86400000),
        reserve: reserve,
        premierJour: premierJour,
      );

  @override
  Future<List<Repas>> composerMenus(ProfilNutritionnel p,
          {int variante = 0, List<Set<Recette>> historique = const [], List<Reserve> reserve = const [], int premierJour = 0}) async =>
      enRepas(p, composer(nutritionniste(p, variante, historique, reserve: reserve, premierJour: premierJour)));

  List<Menu> composer(Nutritionniste n, {List<Menu?>? souhaites}) {
    try {
      return n.composer(souhaites: souhaites);
    } on AucunPlat catch (e) {
      throw ErreurAgentIA('Aucune recette compatible pour le ${e.type.libelle.toLowerCase()}. '
          'Assouplissez vos contraintes dans le profil.');
    }
  }

  List<Repas> enRepas(ProfilNutritionnel p, List<Menu> menus) {
    final lundi = lundiDe(maintenant());
    return [
      for (final (i, m) in menus.indexed)
        Repas(
          jour: lundi.add(Duration(days: i ~/ 3)),
          type: Nutritionniste.typeDe(i),
          portions: p.nbPersonnes,
          recette: m.plat,
          accompagnement: m.complement,
          part: m.part,
        ),
    ];
  }

  @override
  Future<List<Adaptation>> adapterRecette(Recette r, List<Equipement> manquants) async {
    final methodes = _methodes(r);
    final adaptations = <Adaptation>[];
    for (final e in manquants) {
      final m = methodes[e.type.name] as Map<String, dynamic>?;
      if (m == null) continue; // pas de méthode : la recette ne sera pas proposée
      adaptations.add(Adaptation(
        type: TypeAdaptation.equipement,
        description: m['description'] as String,
        ordreEtape: m['ordreEtape'] as int?,
        instruction: m['instruction'] as String?,
        conseil: m['conseil'] as String?,
      ));
    }
    final local = (_savoir['ingredientsLocaux'] as Map<String, dynamic>)[r.id] as String?;
    if (local != null) {
      adaptations.add(Adaptation(type: TypeAdaptation.ingredientLocal, description: local));
    }
    return adaptations;
  }
}
