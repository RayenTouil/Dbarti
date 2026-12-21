import 'ingredient.dart';
import 'produit.dart';
import 'referentiel.dart';

/// ArticleCourse — une ligne de la liste de courses.
/// Associations : « pour » → Ingredient [1] ; « associé à » → Produit [0..1]
/// (0 : l'ingrédient n'est pas au catalogue ; il s'achète « au marché », à son prix de référence).
///
/// Écart documenté : [nbRecettes] (privé) garde le nombre de repas qui utilisent
/// l'ingrédient, affiché à l'écran 16 (« 1 kg · 4 recettes »).
class ArticleCourse {
  ArticleCourse({
    required double quantite,
    required String unite,
    required double prixDT,
    required Ingredient ingredient,
    Produit? produit,
    bool dejaALaMaison = false,
    int nbRecettes = 1,
    double enStock = 0,
  })  : _quantite = quantite,
        _enStock = enStock,
        _unite = unite,
        _prixDT = prixDT,
        _ingredient = ingredient,
        _produit = produit,
        _dejaALaMaison = dejaALaMaison,
        _nbRecettes = nbRecettes;

  final double _quantite;
  final String _unite;
  double _prixDT;
  double _enStock;
  bool _dejaALaMaison;
  final Ingredient _ingredient;
  final Produit? _produit;
  final int _nbRecettes;

  /// Ce qu'il faut pour la semaine (repas déjà cuisinés exclus).
  double get quantite => _quantite;

  /// La part que le frigo couvre déjà.
  double get enStock => _enStock;

  /// Ce qui reste à acheter.
  double get aAcheter => _quantite - _enStock > 1e-6 ? _quantite - _enStock : 0;
  String get unite => _unite;
  double get prixDT => _prixDT;
  bool get dejaALaMaison => _dejaALaMaison;
  Ingredient get ingredient => _ingredient;
  Produit? get produit => _produit;
  int get nbRecettes => _nbRecettes;

  /// Nombre de conditionnements à acheter (2 pour « 2 × 400 g »).
  int get nbConditionnements =>
      _produit == null ? 0 : (_prixDT / _produit.prixDT).round();

  /// Coche ou décoche « déjà à la maison » : l'article est barré et retiré du total.
  /// Un nouvel appui annule le choix (écran 16 : « réversible en un appui »).
  void marquerDejaALaMaison() => _dejaALaMaison = !_dejaALaMaison;

  /// Le frigo couvre [enStock] : il reste [aAcheter] au prix [prixDT].
  void couvrir(double enStock, double prixDT) {
    _enStock = enStock;
    _prixDT = prixDT;
    _dejaALaMaison = aAcheter == 0;
  }

  /// Vrai si aucun produit de l'enseigne ne correspond à l'ingrédient.
  bool aAcheterAilleurs() => _produit == null;

  /// Hors du catalogue de l'enseigne, chiffré au prix de référence (marché, boucherie, vrac).
  bool get auMarche => _produit == null && _prixDT > 0;

  /// Prix compté dans le total : 0 si l'article est déjà à la maison.
  double get prixCompte => _dejaALaMaison ? 0 : _prixDT;

  factory ArticleCourse.depuisJson(Map<String, dynamic> j, Referentiel r, Produit? Function(String) produit) =>
      ArticleCourse(
        quantite: (j['quantite'] as num).toDouble(),
        unite: j['unite'] as String,
        prixDT: (j['prixDT'] as num).toDouble(),
        ingredient: r.ingredient(j['ingredient'] as String),
        produit: j['produit'] == null ? null : produit(j['produit'] as String),
        dejaALaMaison: j['dejaALaMaison'] as bool? ?? false,
        nbRecettes: j['nbRecettes'] as int? ?? 1,
        enStock: (j['enStock'] as num?)?.toDouble() ?? 0,
      );

  Map<String, dynamic> versJson() => {
        'quantite': _quantite,
        'unite': _unite,
        'prixDT': _prixDT,
        'ingredient': _ingredient.id,
        'produit': _produit?.reference,
        'dejaALaMaison': _dejaALaMaison,
        'nbRecettes': _nbRecettes,
        if (_enStock > 0) 'enStock': _enStock,
      };
}
