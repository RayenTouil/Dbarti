import '../outils/horloge.dart';
import '../outils/securite.dart' show nouvelIdentifiant;
import 'catalogue.dart';
import 'ingredient.dart';
import 'referentiel.dart';

/// Où l'aliment attend.
enum Rangement {
  frigo('Frigo'),
  congelateur('Congélateur'),
  placard('Placard');

  const Rangement(this.libelle);
  final String libelle;

  /// La place habituelle d'un aliment : l'épicerie au placard, le frais au frigo.
  static Rangement pour(Ingredient i) => switch (i.rayon) {
        'Surgelés' => congelateur,
        'Épicerie' || 'Boulangerie' => placard,
        _ when Frigo.gardeAuSec.hasMatch(i.id) => placard,
        _ => frigo,
      };
}

/// Un aliment à la maison : quoi, combien, où, et jusqu'à quand.
class ArticleFrigo {
  ArticleFrigo({
    required this.ingredient,
    required this.quantite,
    required this.unite,
    required this.rangement,
    required this.limite,
    String? id,
    DateTime? ajouteLe,
  })  : id = id ?? nouvelIdentifiant(),
        ajouteLe = ajouteLe ?? maintenant();

  final String id;
  final Ingredient ingredient;
  double quantite;

  /// L'unité des recettes (g, ml, pièce, pot).
  final String unite;
  Rangement rangement;

  /// Dernier jour pour le cuisiner ; null : se garde (sel, riz, conserves).
  DateTime? limite;
  final DateTime ajouteLe;

  double get grammes => ingredient.grammes(quantite, unite);

  /// Jours avant la limite : 0 aujourd'hui, négatif si elle est passée.
  int? joursRestants(DateTime aujourdhui) => limite == null ? null : jourSeul(limite!).difference(jourSeul(aujourdhui)).inDays;

  factory ArticleFrigo.depuisJson(Map<String, dynamic> j, Referentiel r) => ArticleFrigo(
        id: j['id'] as String,
        ingredient: r.ingredient(j['ingredient'] as String),
        quantite: (j['quantite'] as num).toDouble(),
        unite: j['unite'] as String,
        rangement: Rangement.values.byName(j['rangement'] as String),
        limite: j['limite'] == null ? null : DateTime.parse(j['limite'] as String),
        ajouteLe: DateTime.parse(j['ajouteLe'] as String),
      );

  Map<String, dynamic> versJson() => {
        'id': id,
        'ingredient': ingredient.id,
        'quantite': quantite,
        'unite': unite,
        'rangement': rangement.name,
        'limite': limite?.toIso8601String(),
        'ajouteLe': ajouteLe.toIso8601String(),
      };
}

/// Un besoin de la semaine : tant de grammes de cet ingrédient pour le repas de ce jour.
typedef Besoin = ({DateTime jour, Ingredient ingredient, double grammes});

/// Mon frigo : ce qu'il y a à la maison (frigo, congélateur, placard), et ce qui en a été fait ce mois-ci.
class Frigo {
  Frigo();

  final List<ArticleFrigo> _articles = [];

  /// Dinars cuisinés depuis le frigo et dinars jetés, par mois (« 2026-11 »).
  final Map<String, double> _cuisine = {};
  final Map<String, double> _jete = {};

  List<ArticleFrigo> get articles => List.unmodifiable(_articles);
  bool get estVide => _articles.isEmpty;

  static String moisDe(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';
  double cuisineCeMois(DateTime d) => _cuisine[moisDe(d)] ?? 0;
  double jeteCeMois(DateTime d) => _jete[moisDe(d)] ?? 0;

  /// Pommes de terre, oignons, ail, courges : au sec, pas au frigo.
  static final gardeAuSec = RegExp(r'pomme-de-terre|patate|oignon|^ail$|echalote|courge|citrouille');
  static final _herbes = RegExp(r'persil|coriandre|menthe|basilic|aneth|ciboulette|salade|laitue|epinard|roquette|blette');
  static final _volailleHachee = RegExp(r'hache|kefta|foie|abats');
  static final _fromage = RegExp(r'fromage|parmesan|emmental|feta|mozzarella|ricotta|halloumi|gruyere|beurre');
  static final _longs = RegExp(r'datte|citron|orange|pomme$|carotte|chou');

  /// Combien de jours un aliment se garde à cet endroit (repères de conservation domestique).
  static int joursDeConservation(Ingredient i, Rangement r) {
    if (r == Rangement.congelateur) return 90;
    final id = i.id;
    if (r == Rangement.placard) {
      return switch (i.rayon) {
        'Épicerie' => 365,
        'Boulangerie' => 3,
        _ when gardeAuSec.hasMatch(id) => 21,
        _ when id.contains('datte') => 60,
        _ => 5,
      };
    }
    return switch (i.categorie) {
      'poisson' || 'fruitsDeMer' => 1,
      'viande' => _volailleHachee.hasMatch(id) ? 1 : 2,
      'oeuf' => 21,
      'laitier' => _fromage.hasMatch(id) ? 14 : 6,
      _ => switch (i.rayon) {
          'Épicerie' => 30, // un pot ouvert (harissa, sauce tomate)
          'Boulangerie' => 4,
          _ when _herbes.hasMatch(id) => 4,
          _ when _longs.hasMatch(id) => 14,
          _ => 7,
        },
    };
  }

  /// Viande, poisson et pain se congèlent ; les légumes frais et les laitages, non.
  static bool seCongele(Ingredient i) =>
      const {'viande', 'poisson', 'fruitsDeMer'}.contains(i.categorie) || i.rayon == 'Boulangerie';

  static DateTime? limitePour(Ingredient i, Rangement r, DateTime depuis) {
    final jours = joursDeConservation(i, r);
    return jours >= 365 ? null : jourSeul(depuis).add(Duration(days: jours));
  }

  /// Ajoute un aliment. Le même aliment, au même endroit et avec la même limite, s'additionne.
  ArticleFrigo ajouter(Ingredient i, double quantite, String unite, {Rangement? rangement, DateTime? limite, bool limiteChoisie = false}) {
    final r = rangement ?? Rangement.pour(i);
    final l = limiteChoisie ? limite : (limite ?? limitePour(i, r, maintenant()));
    for (final a in _articles) {
      if (a.ingredient == i && a.rangement == r && a.unite == unite && _memeLimite(a.limite, l)) {
        a.quantite += quantite;
        return a;
      }
    }
    final a = ArticleFrigo(ingredient: i, quantite: quantite, unite: unite, rangement: r, limite: l);
    _articles.add(a);
    return a;
  }

  static bool _memeLimite(DateTime? a, DateTime? b) => a == null ? b == null : b != null && memeJour(a, b);

  /// Retire l'article (fini, ou jeté : sa valeur compte alors dans « jeté ce mois-ci »).
  void retirer(ArticleFrigo a, {bool jete = false, double valeurDT = 0}) {
    _articles.remove(a);
    if (jete) _jete.update(moisDe(maintenant()), (v) => v + valeurDT, ifAbsent: () => valeurDT);
  }

  /// « Je ne l'ai pas » : plus rien de cet ingrédient à la maison.
  void retirerTout(Ingredient i) => _articles.removeWhere((a) => a.ingredient == i);

  /// Grammes d'un ingrédient encore bons aujourd'hui.
  double grammesDe(Ingredient i, DateTime aujourdhui) => [
        for (final a in _articles)
          if (a.ingredient == i && (a.joursRestants(aujourdhui) ?? 0) >= 0) a.grammes,
      ].fold(0.0, (s, g) => s + g);

  /// Les lots d'un ingrédient, celui qui périme le premier d'abord (le congélateur en dernier).
  List<ArticleFrigo> lotsDe(Ingredient i) => _articles.where((a) => a.ingredient == i).toList()
    ..sort((a, b) {
      if (a.limite == null) return b.limite == null ? 0 : 1;
      if (b.limite == null) return -1;
      return a.limite!.compareTo(b.limite!);
    });

  /// Ce qu'on cuisine sort du frigo, le lot le plus pressé d'abord. Renvoie les grammes pris
  /// pour chaque ingrédient trouvé ; [valeur] donne le prix d'un gramme pour le compteur du mois.
  Map<Ingredient, double> consommer(Map<Ingredient, double> grammes, double Function(Ingredient) valeur) {
    final pris = <Ingredient, double>{};
    final aujourdhui = maintenant();
    for (final MapEntry(key: i, value: g) in grammes.entries) {
      var reste = g;
      for (final a in lotsDe(i)) {
        if (reste <= 0) break;
        if ((a.joursRestants(aujourdhui) ?? 0) < 0) continue; // dépassé : on ne le cuisine pas
        final enUnite = a.ingredient.grammes(1, a.unite);
        final prend = reste < a.grammes ? reste : a.grammes;
        a.quantite -= prend / enUnite;
        reste -= prend;
        if (a.quantite * enUnite < 1) _articles.remove(a);
      }
      if (reste < g) pris[i] = g - reste;
    }
    final dt = pris.entries.fold(0.0, (s, e) => s + e.value * valeur(e.key));
    if (dt > 0) _cuisine.update(moisDe(aujourdhui), (v) => v + dt, ifAbsent: () => dt);
    return pris;
  }

  /// Ce que le frigo couvre des besoins de la semaine, repas par repas, dans l'ordre des jours :
  /// un lot ne sert qu'avant sa limite, et un lot dépassé ne sert plus.
  Map<Ingredient, double> couverture(Iterable<Besoin> besoins, DateTime aujourdhui) {
    final restes = {for (final a in _articles) a: a.grammes};
    final tries = besoins.toList()..sort((a, b) => a.jour.compareTo(b.jour));
    final couvert = <Ingredient, double>{};
    for (final b in tries) {
      var manque = b.grammes;
      for (final a in lotsDe(b.ingredient)) {
        if (manque <= 0) break;
        final l = a.limite;
        if (l != null && (jourSeul(l).isBefore(jourSeul(aujourdhui)) || jourSeul(l).isBefore(jourSeul(b.jour)))) continue;
        final prend = manque < restes[a]! ? manque : restes[a]!;
        restes[a] = restes[a]! - prend;
        manque -= prend;
        couvert[b.ingredient] = (couvert[b.ingredient] ?? 0) + prend;
      }
    }
    return couvert;
  }

  /// À finir dans [jours] jours au plus (ou déjà dépassé), le plus pressé d'abord.
  List<ArticleFrigo> aFinirVite(DateTime aujourdhui, {int jours = 2}) => [
        for (final a in _articles)
          if (a.rangement != Rangement.congelateur && (a.joursRestants(aujourdhui) ?? 999) <= jours) a,
      ]..sort((a, b) => a.joursRestants(aujourdhui)!.compareTo(b.joursRestants(aujourdhui)!));

  /// Prix d'un gramme : le produit de l'enseigne, sinon le prix de référence, sinon 10 DT le kilo.
  static double valeurParGramme(Ingredient i, Catalogue? catalogue) {
    final p = catalogue?.rechercherProduit(i);
    if (p != null) {
      final g = i.grammes(p.contenu.quantite, p.contenu.unite);
      if (g > 0) return p.prixDT / g;
    }
    for (final u in const ['g', 'ml', 'pièce', 'pot']) {
      final prix = i.prixReference(1, u);
      if (prix != null) return prix / i.grammes(1, u);
    }
    return .01;
  }

  factory Frigo.depuisJson(Map<String, dynamic> j, Referentiel r) {
    final f = Frigo();
    for (final a in (j['articles'] as List? ?? const [])) {
      try {
        f._articles.add(ArticleFrigo.depuisJson(a as Map<String, dynamic>, r));
      } on ArgumentError {
        // ingrédient retiré de la base
      }
    }
    for (final (cle, cible) in [('cuisine', f._cuisine), ('jete', f._jete)]) {
      for (final MapEntry(:key, :value) in ((j[cle] as Map?) ?? const {}).entries) {
        cible[key as String] = (value as num).toDouble();
      }
    }
    return f;
  }

  Map<String, dynamic> versJson() => {
        'articles': [for (final a in _articles) a.versJson()],
        'cuisine': _cuisine,
        'jete': _jete,
      };
}
