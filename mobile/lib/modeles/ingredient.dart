import 'enumerations.dart';
import 'nutriments.dart';

/// Ingredient (diagramme : recettes et planning).
class Ingredient {
  Ingredient({
    required String id,
    required String nom,
    required String rayon,
    required double kcalPour100g,
    List<Allergene> allergenes = const [],
    bool estLocal = true,
    this.photoUrl,
    this.creditPhoto,
    this.categorie,
    this.grammesParPiece,
    Nutriments? nutriments,
    Map<String, double> prixParUnite = const {},
  })  : _prixParUnite = Map.unmodifiable(prixParUnite),
        _id = id,
        _nom = nom,
        _rayon = rayon,
        _kcalPour100g = kcalPour100g,
        _allergenes = List.unmodifiable(allergenes),
        _estLocal = estLocal,
        nutriments = nutriments ?? Nutriments.moyens(kcalPour100g);

  final String _id;
  final String _nom;
  final String _rayon;
  final double _kcalPour100g;
  final List<Allergene> _allergenes;
  final bool _estLocal;

  /// Photo libre (Wikimedia Commons) et son crédit « auteur, licence », si elle existe.
  final String? photoUrl;
  final String? creditPhoto;

  /// Origine : viande, poisson, fruitsDeMer, oeuf, laitier, miel ou vegetal.
  final String? categorie;

  /// Poids moyen d'une pièce (œuf : 55 g).
  final double? grammesParPiece;

  /// Pour 100 g.
  final Nutriments nutriments;

  /// Grammes de [quantite] dans l'[unite] des recettes (g, ml, pièce, pot de 125 g).
  double grammes(double quantite, String unite) => switch (unite) {
        'pièce' => quantite * (grammesParPiece ?? 100),
        'pot' => quantite * 125,
        _ => quantite,
      };

  /// La même quantité dans une autre unité : 360 g de tomates → 3 pièces.
  double convertir(double quantite, String de, String vers) => de == vers ? quantite : grammes(quantite, de) / grammes(1, vers);

  /// Prix de référence en dinars pour 1 g, 1 ml, 1 pièce ou 1 pot (serveur/donnees/monde/prix.txt) :
  /// il chiffre l'ingrédient quand le catalogue de l'enseigne ne le vend pas.
  final Map<String, double> _prixParUnite;

  /// Prix de [quantite] dans l'[unite] des recettes ; null sans prix de référence pour cette unité.
  double? prixReference(double quantite, String unite) =>
      _prixParUnite[unite] == null ? null : quantite * _prixParUnite[unite]!;

  String get id => _id;
  String get nom => _nom;
  String get rayon => _rayon;
  double get kcalPour100g => _kcalPour100g;
  List<Allergene> get allergenes => _allergenes;
  bool get estLocal => _estLocal;

  /// Le même rayon sous un seul nom : « épicerie », « Épicerie asiatique » et « épices » → « Épicerie ».
  static String rayonCommun(String rayon) {
    if (rayon == 'Crèmerie, viande') return rayon; // les données livrées avec l'application
    final r = rayon.toLowerCase();
    bool a(String mots) => RegExp(mots).hasMatch(r);
    if (a('mer|poisson')) return 'Poissonnerie';
    if (a('légumes secs|légumineuse')) return 'Épicerie';
    if (a('légume|fruit|herbe')) return 'Fruits et légumes';
    if (a('crèm|lait')) return 'Crèmerie';
    if (a('bouch|viande|charcut|volaille')) return 'Boucherie';
    if (a('boulang|pâtiss')) return 'Boulangerie';
    if (a('surgel')) return 'Surgelés';
    if (a('boisson')) return 'Boissons';
    return 'Épicerie';
  }

  factory Ingredient.depuisJson(Map<String, dynamic> j) => Ingredient(
        id: j['id'] as String,
        nom: j['nom'] as String,
        rayon: rayonCommun(j['rayon'] as String),
        kcalPour100g: (j['kcalPour100g'] as num).toDouble(),
        allergenes: [
          for (final a in (j['allergenes'] as List? ?? const []))
            enumDepuisNom(Allergene.values, a as String),
        ],
        estLocal: j['estLocal'] as bool? ?? true,
        categorie: j['categorie'] as String?,
        grammesParPiece: (j['grammesParPiece'] as num?)?.toDouble(),
        nutriments: Nutriments.depuisJson(j['nutriments']),
        photoUrl: j['photoUrl'] as String?,
        creditPhoto: switch (j['photo']) {
          {'licence': final String licence} && final Map p => '${p['auteur'] ?? 'auteur inconnu'}, $licence',
          _ => null,
        },
        prixParUnite: {
          for (final MapEntry(:key, :value) in ((j['prixParUnite'] as Map?) ?? const {}).entries)
            key as String: (value as num).toDouble(),
        },
      );

  @override
  bool operator ==(Object other) => other is Ingredient && other._id == _id;

  @override
  int get hashCode => _id.hashCode;
}
