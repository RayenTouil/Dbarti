import '../donnees/depot_donnees.dart';
import '../modeles/adaptation.dart';
import '../modeles/enumerations.dart';
import '../modeles/equipement.dart';
import '../modeles/profil_nutritionnel.dart';
import '../modeles/recette.dart';
import '../modeles/repas.dart';
import '../outils/horloge.dart';
import 'agent_ia.dart';

/// Agent IA par défaut : à base de règles, hors ligne, sans clé.
/// Sa « connaissance » est dans assets/donnees/agent_ia.json :
/// - les semaines types par régime (quels plats à quel repas),
/// - les méthodes de remplacement quand un appareil manque,
/// - les ingrédients remplacés par un produit local.
class AgentIALocal implements AgentIA {
  AgentIALocal(this._depot);

  final DepotDonnees _depot;

  /// Les recettes et ingrédients où l'agent choisit.
  DepotDonnees get depot => _depot;

  Map<String, dynamic> get _savoir => _depot.connaissancesAgent;

  /// Types de repas où une recette peut être servie.
  List<TypeRepas> typesDe(Recette r) => [
        for (final t in (_savoir['typesDeRepas'] as Map<String, dynamic>)[r.id] as List? ?? const [])
          enumDepuisNom(TypeRepas.values, t as String),
      ];

  /// Peut être servie à ce repas : au déjeuner et au dîner, seulement un vrai plat
  /// (une salade, une méchouia ou un riz seul accompagnent, ils ne font pas le repas).
  bool servieAuRepas(Recette r, TypeRepas t) =>
      typesDe(r).contains(t) && (t == TypeRepas.petitDejeuner || r.estPlatPrincipal);

  /// Les repas où la recette peut être le plat.
  List<TypeRepas> typesServis(Recette r) => [for (final t in typesDe(r)) if (servieAuRepas(r, t)) t];

  @override
  bool secours = false;

  @override
  Future<List<Repas>> composerMenus(ProfilNutritionnel p, {int variante = 0}) async {
    final lundi = lundiDe(maintenant());
    final semaines = _savoir['semainesTypes'] as Map<String, dynamic>;
    final semaine = (semaines[p.regime.name] ?? semaines['aucun']) as Map<String, dynamic>;
    final repas = <Repas>[];
    final fois = <Recette, int>{}; // pas plus de deux fois le même plat dans la semaine
    for (var jour = 0; jour < 7; jour++) {
      for (final type in TypeRepas.values) {
        // Première semaine : la semaine type. Ensuite : toutes les recettes de la base, décalées.
        final prevue = [
          for (final id in semaine[type.name] as List)
            if (servieAuRepas(_depot.recette(id as String), type)) _depot.recette(id),
        ];
        final rotation = variante == 0 && prevue.isNotEmpty ? prevue : _toutes(type, variante);
        final recette = _choisir(rotation, variante == 0 ? jour : jour * 3 + type.index, p, fois);
        fois[recette] = (fois[recette] ?? 0) + 1;
        repas.add(Repas(
          jour: lundi.add(Duration(days: jour)),
          type: type,
          portions: p.nbPersonnes,
          recette: recette,
        ));
      }
    }
    return repas;
  }

  /// Toutes les recettes servies à ce repas, dans un ordre qui dépend de la variante.
  List<Recette> _toutes(TypeRepas type, int variante) {
    final l = [for (final r in _depot.recettes) if (servieAuRepas(r, type)) r]..sort((a, b) => a.id.compareTo(b.id));
    if (l.isEmpty) return l;
    final decalage = (variante * 7) % l.length;
    return [...l.sublist(decalage), ...l.sublist(0, decalage)];
  }

  /// Le plat prévu ce jour-là s'il respecte le régime et le temps maximal ;
  /// sinon le suivant de la semaine type qui les respecte.
  /// Un plat déjà servi deux fois cette semaine ([fois]) passe après les autres.
  Recette _choisir(List<Recette> rotation, int jour, ProfilNutritionnel p, Map<Recette, int> fois) {
    bool convient(Recette r, {required bool avecTemps, required bool varie}) =>
        r.convientAuRegime(p.regime) &&
        (!avecTemps || r.tempsPreparationMin <= p.tempsMaxMinutes) &&
        (!varie || (fois[r] ?? 0) < 2);
    for (final (avecTemps, varie) in [(true, true), (true, false), (false, true), (false, false)]) {
      for (var k = 0; k < rotation.length; k++) {
        final r = rotation[(jour + k) % rotation.length];
        if (convient(r, avecTemps: avecTemps, varie: varie)) return r;
      }
    }
    return rotation[jour % rotation.length];
  }

  @override
  Future<List<Adaptation>> adapterRecette(Recette r, List<Equipement> manquants) async {
    final methodes = (_savoir['methodes'] as Map<String, dynamic>)[r.id] as Map<String, dynamic>? ?? const {};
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

  /// Recettes du même type de repas, les plus proches en calories d'abord.
  @override
  Future<List<Recette>> proposerRecettes(Repas repas, int n) async {
    final candidats = [
      for (final r in _depot.recettes)
        if (r != repas.recette && servieAuRepas(r, repas.type)) r,
    ];
    final ordre = {for (var i = 0; i < candidats.length; i++) candidats[i]: i};
    candidats.sort((a, b) {
      final ecart = (a.kcalParPortion - repas.kcal).abs().compareTo((b.kcalParPortion - repas.kcal).abs());
      return ecart != 0 ? ecart : ordre[a]!.compareTo(ordre[b]!);
    });
    return candidats.take(n).toList();
  }
}
