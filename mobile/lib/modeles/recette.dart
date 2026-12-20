import 'enumerations.dart';
import 'equipement.dart';
import 'etape_recette.dart';
import 'ingredient.dart';
import 'ligne_ingredient.dart';
import 'nutriments.dart';
import 'referentiel.dart';

/// Recette (diagramme : recettes et planning).
/// Composition : 1 ◆— 1..* LigneIngredient (« liste ») et 1 ◆— 1..* EtapeRecette {ordonnées}.
/// Association : « nécessite » → Equipement [0..*].
class Recette {
  Recette({
    required String id,
    required String titre,
    required String photoUrl,
    required int tempsPreparationMin,
    required int portions,
    required int kcalParPortion,
    required List<Regime> regimesCompatibles,
    required String cuisine,
    this.pays = '',
    this.ajouteeLe,
    required List<LigneIngredient> lignes,
    required List<EtapeRecette> etapes,
    List<Equipement> equipements = const [],
    Map<String, dynamic> origine = const {},
    RoleRecette role = RoleRecette.plat,
  })  : assert(lignes.isNotEmpty && etapes.isNotEmpty),
        _id = id,
        _titre = titre,
        _photoUrl = photoUrl,
        _tempsPreparationMin = tempsPreparationMin,
        _portions = portions,
        _kcalParPortion = kcalParPortion,
        _regimesCompatibles = List.unmodifiable(regimesCompatibles),
        _cuisine = cuisine,
        _lignes = List.of(lignes),
        _etapes = List.of(etapes)..sort((a, b) => a.ordre.compareTo(b.ordre)),
        _equipements = List.unmodifiable(equipements),
        _origine = Map.unmodifiable(origine),
        _role = role;

  final String _id;
  final String _titre;
  final String _photoUrl;
  final int _tempsPreparationMin;
  int _portions;
  final int _kcalParPortion;
  final List<Regime> _regimesCompatibles;
  final String _cuisine;

  /// Pays d'origine (« Tunisie »), vide s'il n'est pas connu.
  final String pays;

  /// Jour d'arrivée d'une recette trouvée la nuit, pour le filtre « Nouvelles ».
  final DateTime? ajouteeLe;
  final List<LigneIngredient> _lignes;
  final List<EtapeRecette> _etapes;
  final List<Equipement> _equipements;
  final Map<String, dynamic> _origine;
  final RoleRecette _role;

  String get id => _id;
  String get titre => _titre;
  String get photoUrl => _photoUrl;
  int get tempsPreparationMin => _tempsPreparationMin;
  int get portions => _portions;
  int get kcalParPortion => _kcalParPortion;
  List<Regime> get regimesCompatibles => _regimesCompatibles;
  String get cuisine => _cuisine;
  List<LigneIngredient> get lignes => List.unmodifiable(_lignes);
  List<EtapeRecette> get etapes => List.unmodifiable(_etapes);
  List<Equipement> get equipements => _equipements;
  RoleRecette get role => _role;

  /// Protéines, glucides, lipides et fibres par portion, calculés depuis les ingrédients.
  late final Nutriments nutriments = _lignes.fold(
      Nutriments.zero, (s, l) => s + l.ingredient.nutriments * (l.ingredient.grammes(l.quantite, l.unite) / 100 / _portions));

  /// Soupe assez nourrissante pour être le repas (chorba, harira, lablabi…).
  static const kcalSoupeRepas = 450;

  /// Peut être le plat d'un déjeuner ou d'un dîner (une salade ou un riz seul, non).
  bool get estPlatPrincipal =>
      _role == RoleRecette.plat || (_role == RoleRecette.soupe && _kcalParPortion >= kcalSoupeRepas);

  /// Arrivée ces 7 derniers jours.
  bool estNouvelle(DateTime jour) => ajouteeLe != null && jour.difference(ajouteeLe!).inDays < 7;

  /// Vrai si la photo montre un ingrédient et pas le plat : on dessine alors une assiette d'ingrédients.
  bool get sansPhotoDuPlat => _photoUrl.isEmpty || (_origine['photoDe'] as String? ?? '').isNotEmpty;

  /// D'où vient la recette et sa photo : `source` {nom, url, licence}, `photo` {auteur, licence, page},
  /// `statut` (« verifiee » ou « a_verifier » quand un ingrédient attend la vérification de ses allergènes).
  Map<String, dynamic> get origine => _origine;
  bool get aVerifier => _origine['statut'] == 'a_verifier';

  /// Vrai si au moins un ingrédient porte un des allergènes donnés.
  bool contientAllergene(List<Allergene> allergies) => _lignes.any(
      (l) => l.ingredient.allergenes.any(allergies.contains));

  /// Vrai si la recette utilise un des ingrédients exclus.
  bool contientIngredient(List<Ingredient> exclus) =>
      _lignes.any((l) => exclus.contains(l.ingredient));

  /// Appareils nécessaires que l'utilisateur n'a pas.
  List<Equipement> equipementsManquants(List<Equipement> dispo) =>
      _equipements.where((e) => !dispo.contains(e)).toList();

  /// Recalcule les quantités pour [n] portions (écran 14).
  void ajusterPortions(int n) {
    if (n < 1 || n == _portions) return;
    final facteur = n / _portions;
    for (final l in _lignes) {
      l.quantite = l.quantite * facteur;
    }
    _portions = n;
  }

  /// Pour une portion plus copieuse ou plus légère (Repas.part), sans changer le nombre de portions.
  void multiplierQuantites(double facteur) {
    for (final l in _lignes) {
      l.quantite = l.quantite * facteur;
    }
  }

  /// Vrai si la recette convient au régime (AUCUN : toutes les recettes conviennent).
  bool convientAuRegime(Regime regime) =>
      regime == Regime.aucun || _regimesCompatibles.contains(regime);

  /// Copie indépendante, pour ajuster les portions à l'écran sans toucher la base.
  Recette copie(Referentiel r) => Recette.depuisJson(versJson(), r);

  factory Recette.depuisJson(Map<String, dynamic> j, Referentiel r) => Recette(
        id: j['id'] as String,
        titre: j['titre'] as String,
        photoUrl: j['photoUrl'] as String? ?? '',
        tempsPreparationMin: j['tempsPreparationMin'] as int,
        portions: j['portions'] as int,
        kcalParPortion: j['kcalParPortion'] as int,
        regimesCompatibles: [
          for (final x in j['regimesCompatibles'] as List) enumDepuisNom(Regime.values, x as String),
        ],
        cuisine: j['pays'] == 'Tunisie' ? 'Tunisienne' : j['cuisine'] as String,
        pays: j['pays'] as String? ?? '',
        ajouteeLe: DateTime.tryParse(j['ajouteeLe'] as String? ?? ''),
        lignes: [
          for (final l in j['lignes'] as List) LigneIngredient.depuisJson(l as Map<String, dynamic>, r),
        ],
        etapes: [
          for (final e in j['etapes'] as List) EtapeRecette.depuisJson(e as Map<String, dynamic>),
        ],
        equipements: [
          for (final t in (j['equipements'] as List? ?? const []))
            r.equipement(enumDepuisNom(TypeEquipement.values, t as String)),
        ],
        origine: {
          for (final k in const ['source', 'photo', 'statut', 'photoDe'])
            if (j[k] != null) k: j[k],
        },
        // Sans rôle (recette d'avant les rôles) : un plat, comme avant.
        role: RoleRecette.values.asNameMap()[j['role']] ?? RoleRecette.plat,
      );

  Map<String, dynamic> versJson() => {
        'id': _id,
        'titre': _titre,
        'photoUrl': _photoUrl,
        'tempsPreparationMin': _tempsPreparationMin,
        'portions': _portions,
        'kcalParPortion': _kcalParPortion,
        'regimesCompatibles': [for (final x in _regimesCompatibles) x.name],
        'cuisine': _cuisine,
        if (pays.isNotEmpty) 'pays': pays,
        if (ajouteeLe != null) 'ajouteeLe': ajouteeLe!.toIso8601String(),
        'lignes': [for (final l in _lignes) l.versJson()],
        'etapes': [for (final e in _etapes) e.versJson()],
        'equipements': [for (final e in _equipements) e.type.name],
        'role': _role.name,
        ..._origine,
      };

  @override
  bool operator ==(Object other) => other is Recette && other._id == _id;

  @override
  int get hashCode => _id.hashCode;
}
