import 'dart:collection';

import '../outils/horloge.dart';
import '../outils/securite.dart';
import 'article_course.dart';
import 'catalogue.dart';
import 'frigo.dart';
import 'ingredient.dart';
import 'planning_semaine.dart';
import 'produit.dart';
import 'referentiel.dart';

/// ListeCourses — la liste chiffrée créée depuis le planning.
/// Composition « regroupe » 1 ◆— 1..* ArticleCourse.
///
/// Écart documenté : la liste garde une référence privée vers le catalogue de
/// l'enseigne du profil, pour pouvoir chiffrer les articles dans generer().
class ListeCourses {
  ListeCourses({required Catalogue catalogue, String? id, DateTime? dateCreation})
      : _catalogue = catalogue,
        _id = id ?? nouvelIdentifiant(),
        _dateCreation = dateCreation ?? maintenant();

  /// Ordre des rayons, celui d'un parcours en magasin (écran 16).
  static const ordreRayons = [
    'Fruits et légumes', 'Épicerie', 'Crèmerie, viande', 'Crèmerie', 'Boucherie', 'Poissonnerie', 'Boulangerie', 'Boissons', 'Surgelés', //
  ];

  final String _id;
  DateTime _dateCreation;
  double _totalDT = 0;
  final List<ArticleCourse> _articles = [];
  final Catalogue _catalogue;

  /// Les besoins repas par repas (pour savoir ce que le frigo couvre, et jusqu'à quand).
  final List<Besoin> _besoins = [];
  final Map<Ingredient, String> _unites = {};

  /// Le produit de l'enseigne choisi pour chaque ingrédient.
  final Map<Ingredient, Produit?> _produits = {};

  String get id => _id;
  DateTime get dateCreation => _dateCreation;
  double get totalDT => _totalDT;
  List<ArticleCourse> get articles => List.unmodifiable(_articles);
  Catalogue get catalogue => _catalogue;

  /// Construit les articles à partir des 21 repas (séquence 5, messages 3 à 13) :
  /// les quantités d'un même ingrédient sont additionnées, puis chaque ingrédient est
  /// associé au produit du catalogue (sinon chiffré à son prix de référence, « au marché »).
  /// Les articles déjà cochés « déjà à la maison » le restent. Avec [frigo], ce qui attend à la
  /// maison n'est plus acheté ; les repas déjà cuisinés ne comptent plus.
  void generer(PlanningSemaine planning, {Frigo? frigo}) {
    final dejaALaMaison = {for (final a in _articles) if (a.dejaALaMaison) a.ingredient.id};

    // Additionner les quantités par ingrédient (message 5), dans une seule unité : une recette compte
    // les tomates en pièces, une autre en grammes.
    _choisirLesUnites(planning);
    final grammes = <Ingredient, double>{};
    final quantites = <Ingredient, double>{};
    final unites = _unites;
    final recettes = <Ingredient, int>{};
    _besoins.clear();
    for (final repas in planning.repas) {
      if (repas.cuisine) continue;
      for (final recette in repas.recettes) { // le plat et son accompagnement
        final facteur = repas.portions * repas.part / recette.portions;
        for (final ligne in recette.lignes) {
          final ing = ligne.ingredient;
          quantites[ing] = (quantites[ing] ?? 0) + ing.convertir(ligne.quantite * facteur, ligne.unite, unites[ing]!);
          recettes[ing] = (recettes[ing] ?? 0) + 1;
          grammes[ing] = (grammes[ing] ?? 0) + ing.grammes(ligne.quantite * facteur, ligne.unite);
          _besoins.add((jour: repas.jour, ingredient: ing, grammes: ing.grammes(ligne.quantite * facteur, ligne.unite)));
        }
      }
    }

    // Un produit par ingrédient, sinon le prix de référence de l'ingrédient (« au marché »).
    _articles.clear();
    _produits.clear();
    for (final entree in quantites.entries) {
      final ingredient = entree.key;
      final besoin = entree.value;
      final produit = _produits[ingredient] = _catalogue.rechercherProduit(ingredient, grammes: grammes[ingredient]);
      assert(produit == null || produit.contenu.unite == unites[ingredient],
          'Unité incohérente pour ${ingredient.nom} : ${produit.contenu.unite} / ${unites[ingredient]}');
      _articles.add(ArticleCourse(
        quantite: besoin,
        unite: unites[ingredient]!,
        prixDT: prixDe(ingredient, besoin),
        ingredient: ingredient,
        produit: produit,
        dejaALaMaison: frigo == null && dejaALaMaison.contains(ingredient.id),
        nbRecettes: recettes[ingredient]!,
      ));
    }
    _dateCreation = maintenant();
    if (frigo != null) couvrir(frigo);
    calculerTotal();
  }

  /// L'unité de chaque article : celle du produit de l'enseigne ; sinon celle des recettes,
  /// et en grammes quand elles n'ont pas toutes la même.
  void _choisirLesUnites(PlanningSemaine planning) {
    final vues = <Ingredient, Set<String>>{};
    for (final repas in planning.repas) {
      if (repas.cuisine) continue;
      for (final recette in repas.recettes) {
        for (final ligne in recette.lignes) {
          vues.putIfAbsent(ligne.ingredient, () => {}).add(ligne.unite);
        }
      }
    }
    _unites.clear();
    vues.forEach((ing, unites) {
      final produit = _catalogue.rechercherProduit(ing);
      _unites[ing] = produit?.contenu.unite ??
          (unites.length == 1 || ing.prixReference(1, 'g') == null
              ? unites.firstWhere((u) => ing.prixReference(1, u) != null, orElse: () => unites.first)
              : 'g');
    });
  }

  /// Au marché, on n'achète pas 6,5 citrons : les pièces et les pots sont entiers.
  static double aPrendre(double quantite, String unite) =>
      unite == 'pièce' || unite == 'pot' ? (quantite - 1e-6).ceilToDouble() : quantite;

  /// Prix de [quantite] d'un ingrédient : des conditionnements entiers de l'enseigne,
  /// sinon le prix de référence (« au marché »).
  double prixDe(Ingredient ingredient, double quantite) {
    if (quantite <= 0) return 0;
    final produit = _produits[ingredient] ?? _catalogue.rechercherProduit(ingredient);
    if (produit != null) {
      final nb = (quantite / produit.contenu.quantite - 1e-9).ceil().clamp(1, 1000);
      return _arrondi(nb * produit.prixDT);
    }
    final unite = _unites[ingredient] ?? 'g';
    return _arrondi(ingredient.prixReference(aPrendre(quantite, unite), unite) ?? 0);
  }

  /// Ce que le frigo couvre, article par article ; il ne reste à acheter que le reste.
  void couvrir(Frigo frigo) {
    if (_besoins.isEmpty) return; // liste relue sans son planning : elle sera recalculée
    final couvert = frigo.couverture(_besoins, maintenant());
    for (final a in _articles) {
      final g = couvert[a.ingredient] ?? 0;
      final enStock = g <= 0 ? 0.0 : g / a.ingredient.grammes(1, a.unite);
      final stock = enStock > a.quantite ? a.quantite : enStock;
      a.couvrir(stock, prixDe(a.ingredient, a.quantite - stock));
    }
    calculerTotal();
  }

  /// Le dernier jour où la semaine utilise cet ingrédient (pour le ranger au bon endroit).
  DateTime? derniereUtilisation(Ingredient i) {
    DateTime? d;
    for (final b in _besoins) {
      if (b.ingredient == i && (d == null || b.jour.isAfter(d))) d = b.jour;
    }
    return d;
  }

  /// Ce qu'on rapporte du magasin pour cet article : des conditionnements entiers.
  double quantiteAchetee(ArticleCourse a) {
    final p = a.produit;
    final manque = a.aAcheter > 0 ? a.aAcheter : a.quantite;
    if (p == null) return aPrendre(manque, a.unite);
    return (manque / p.contenu.quantite - 1e-9).ceil().clamp(1, 1000) * p.contenu.quantite;
  }

  /// Somme des articles à acheter, sans ceux « déjà à la maison ».
  double calculerTotal() {
    _totalDT = _arrondi(_articles.fold(0.0, (s, a) => s + a.prixCompte));
    return _totalDT;
  }

  /// Ce qu'il reste du budget (négatif si la liste le dépasse).
  double resteBudget(double budgetDT) => _arrondi(budgetDT - _totalDT);

  /// Articles groupés par rayon, dans l'ordre du parcours en magasin.
  Map<String, List<ArticleCourse>> articlesParRayon() {
    final groupes = <String, List<ArticleCourse>>{};
    for (final a in _articles) {
      groupes.putIfAbsent(a.ingredient.rayon, () => []).add(a);
    }
    int rang(String rayon) {
      final i = ordreRayons.indexOf(rayon);
      return i < 0 ? ordreRayons.length : i;
    }

    final cles = groupes.keys.toList()..sort((a, b) => rang(a).compareTo(rang(b)));
    return LinkedHashMap.fromEntries([for (final c in cles) MapEntry(c, groupes[c]!)]);
  }

  /// Nombre d'articles comptés dans le total.
  int get nbArticlesComptes => _articles.where((a) => a.prixCompte > 0).length;

  static double _arrondi(double x) => (x * 1000).round() / 1000;

  factory ListeCourses.depuisJson(Map<String, dynamic> j, Referentiel r, Catalogue catalogue) {
    final liste = ListeCourses(
      catalogue: catalogue,
      id: j['id'] as String,
      dateCreation: DateTime.parse(j['dateCreation'] as String),
    );
    for (final a in j['articles'] as List) {
      liste._articles.add(ArticleCourse.depuisJson(a as Map<String, dynamic>, r, (ref) {
        for (final p in catalogue.produits) {
          if (p.reference == ref) return p;
        }
        return null;
      }));
    }
    liste.calculerTotal();
    return liste;
  }

  Map<String, dynamic> versJson() => {
        'id': _id,
        'dateCreation': _dateCreation.toIso8601String(),
        'totalDT': _totalDT,
        'articles': [for (final a in _articles) a.versJson()],
      };
}
