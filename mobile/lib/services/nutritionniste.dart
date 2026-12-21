import 'dart:math' as math;

import '../modeles/catalogue.dart';
import '../modeles/enumerations.dart';
import '../modeles/frigo.dart';
import '../modeles/ingredient.dart';
import '../modeles/ligne_ingredient.dart';
import '../modeles/liste_courses.dart';
import '../modeles/nutriments.dart';
import '../modeles/produit.dart';
import '../modeles/profil_nutritionnel.dart';
import '../modeles/recette.dart';

/// Un des 21 repas composés : le plat, ce qui le complète s'il le faut, et la taille de l'assiette.
class Menu {
  const Menu(this.plat, {this.complement, this.part = 1});
  final Recette plat;
  final Recette? complement;
  final double part;
}

/// Ce qui attend à la maison : [grammes] pour tout le foyer, à cuisiner au plus tard le jour
/// [jourLimite] (0 = lundi de la semaine) ; null : se garde (riz, conserves, congélateur loin).
class Reserve {
  const Reserve(this.ingredient, this.grammes, {this.jourLimite});
  final Ingredient ingredient;
  final double grammes;
  final int? jourLimite;
}

/// Compose la semaine comme un nutritionniste : il n'y a ni semaine type, ni règle « plat +
/// accompagnement ». Chaque semaine possible reçoit une note ([cout]) selon ce qui compte pour
/// la personne, et la recherche garde la meilleure :
///  1. les besoins du jour : calories, protéines, fibres, lipides (et glucides pour la glycémie) ;
///  2. la satiété à chaque repas : assez d'énergie et de protéines, des légumes ;
///  3. le pays : la part voulue des repas vient de la cuisine de l'utilisateur ;
///  4. le plaisir : ses goûts, ses cuisines, rien qui se répète (plat, viande, féculent, style) ;
///  5. la vie réelle : le temps en semaine, le budget ;
///  6. rien ne se jette : ce qui attend dans le frigo est cuisiné avant sa date.
/// [premierJour] : les jours avant (déjà passés) ne peuvent plus utiliser le frigo.
/// Les recettes reçues sont déjà sûres (allergies, régime, appareils) : il ne décide jamais de ça.
class Nutritionniste {
  Nutritionniste(
    this.profil,
    Iterable<Recette> sures, {
    required bool Function(Recette, TypeRepas) servie,
    List<Set<Recette>> historique = const [],
    Catalogue? catalogue,
    int graine = 0,
    List<Reserve> reserve = const [],
    int premierJour = 0,
  })  : _hasard = math.Random(graine),
        _catalogue = catalogue,
        reserve = List.unmodifiable(reserve),
        _premierJour = premierJour {
    for (final (k, r) in this.reserve.indexed) {
      _lots.putIfAbsent(r.ingredient, () => []).add(k);
      _valeurs.add(Frigo.valeurParGramme(r.ingredient, catalogue));
    }
    for (final l in _lots.values) {
      l.sort((a, b) => (this.reserve[a].jourLimite ?? 1 << 20).compareTo(this.reserve[b].jourLimite ?? 1 << 20));
    }
    final l = [for (final r in sures) if (!_horsMenu(r)) r]..sort((a, b) => a.id.compareTo(b.id));
    for (final r in l) {
      final f = _fiche(r, historique);
      for (final t in TypeRepas.values) {
        final bonne = t == TypeRepas.petitDejeuner ? r.role != RoleRecette.dessert : r.estPlatPrincipal;
        if (bonne && servie(r, t)) plats[t]!.add(f);
      }
      if (_complete(r)) complements.add(f);
    }
    // Trop peu de plats du pays : on ne vise pas plus de deux fois chacun dans la semaine.
    var possibles = 0;
    for (final (t, places) in [(TypeRepas.petitDejeuner, 7), (TypeRepas.dejeuner, 14)]) {
      possibles += math.min(places, 2 * plats[t]!.where((f) => f.duPays).length);
    }
    _ciblePays = math.min((profil.partPays * 21 / 100).ceil(), possibles);
  }

  final ProfilNutritionnel profil;
  final math.Random _hasard;
  final Catalogue? _catalogue;
  late final int _ciblePays;

  /// Ce qui attend à la maison.
  final List<Reserve> reserve;
  final int _premierJour;
  final _lots = <Ingredient, List<int>>{};
  final _valeurs = <double>[];
  late final _sortis = List<double>.filled(reserve.length, 0);

  /// Les ingrédients de toutes les recettes, numérotés, et ce que coûtent tant de grammes de chacun.
  final _rangs = <Ingredient, int>{};
  final _tarifs = <double Function(double)>[];
  final _besoins = <double>[];

  final plats = {for (final t in TypeRepas.values) t: <Fiche>[]};
  final complements = <Fiche>[];
  final _fiches = <Recette, Fiche>{};

  static const partsDuJour = {TypeRepas.petitDejeuner: .25, TypeRepas.dejeuner: .40, TypeRepas.diner: .35};
  static const _parts = [.75, 1.0, 1.25, 1.5, 1.75, 2.0];
  static const fibresParJour = 25.0; // repère de l'EFSA pour un adulte

  static TypeRepas typeDe(int place) => TypeRepas.values[place % 3];

  /// Porc et alcool : jamais mis d'office dans une semaine. Ces recettes restent dans « Recettes ».
  static final _porcOuAlcool = RegExp(r'porc|bacon|jambon|pepperoni|salami|vin-blanc|sherry|liqueur');
  static bool _horsMenu(Recette r) => r.lignes.any((l) => _porcOuAlcool.hasMatch(l.ingredient.id));

  static bool _complete(Recette r) => switch (r.role) {
        RoleRecette.accompagnement || RoleRecette.entree || RoleRecette.dessert => r.kcalParPortion <= 700,
        RoleRecette.soupe => r.kcalParPortion <= 350, // une petite soupe ouvre le repas
        _ => false,
      };

  // ---------------------------------------------------------------- Ce qu'on sait de chaque recette

  Fiche _fiche(Recette r, List<Set<Recette>> historique) => _fiches[r] ??= Fiche(
        r,
        achats: _achats(r),
        duPays: profil.pays.isNotEmpty && r.pays == profil.pays,
        agrement: _agrement(r, historique),
        usages: [
          for (final l in r.lignes)
            if (_lots.containsKey(l.ingredient)) (l.ingredient, l.ingredient.grammes(l.quantite, l.unite) / r.portions),
        ],
        presse: r.lignes.any((l) => _lots[l.ingredient]?.any((k) => (reserve[k].jourLimite ?? 99) <= _premierJour + 3) ?? false),
      );

  /// Le goût, en points : négatif = envie. Une part de hasard change la semaine à chaque fois.
  double _agrement(Recette r, List<Set<Recette>> historique) {
    var points = _hasard.nextDouble() * 4;
    points += switch (profil.gouts[r.id]) { 1 => -5, -1 => 14, _ => 0 };
    if (profil.cuisinesPreferees.contains(r.cuisine)) points -= 2.5;
    // Du plus récent au plus ancien : un plat de la semaine dernière attend un peu.
    for (final (i, semaine) in historique.reversed.indexed) {
      if (semaine.contains(r)) points += 12 / (i + 1);
    }
    return points;
  }

  /// Ce qu'une portion demande d'acheter : (rang de l'ingrédient, grammes).
  List<(int, double)> _achats(Recette r) => [
        for (final l in r.lignes) (_rang(l), l.ingredient.grammes(l.quantite, l.unite) / r.portions),
      ];

  int _rang(LigneIngredient l) => _rangs.putIfAbsent(l.ingredient, () {
        _tarifs.add(_tarif(l.ingredient, l.unite));
        _besoins.add(0);
        return _tarifs.length - 1;
      });

  double Function(double) _tarif(Ingredient i, String unite) {
    final offres = [
      for (final p in _catalogue?.produits ?? const <Produit>[])
        if (p.ingredient == i) (i.grammes(p.contenu.quantite, p.contenu.unite), p.prixDT),
    ];
    if (offres.isNotEmpty) {
      return (g) => offres.map((o) => (g / o.$1 - 1e-9).ceil() * o.$2).reduce(math.min);
    }
    final parUnite = i.prixReference(1, unite) ?? 0, grammes = i.grammes(1, unite);
    return (g) => ListeCourses.aPrendre(g / grammes, unite) * parUnite;
  }

  // ---------------------------------------------------------------- La note d'une semaine

  /// Plus c'est bas, mieux c'est. [souhaites] : le plat voulu par l'IA à chaque place (ou null).
  double cout(List<Menu> semaine, {List<Recette?>? souhaites}) =>
      _cout([for (final m in semaine) _Choix(_fiches[m.plat]!, m.complement == null ? null : _fiches[m.complement], m.part)], souhaites);

  double _cout(List<_Choix> s, List<Recette?>? souhaites) {
    var c = 0.0;
    for (var i = 0; i < s.length; i++) {
      c += _coutDuRepas(s[i], i);
      if (souhaites?[i] case final r? when r != s[i].plat.recette) c += 12;
    }
    for (var j = 0; j < 7; j++) {
      c += _coutDuJour(s[3 * j], s[3 * j + 1], s[3 * j + 2]);
    }
    return c + _coutDeLaVariete(s) + _coutDeLaSemaine(s);
  }

  static double _carre(double x) => x * x;
  static double _manque(double valeur, double cible) => cible <= 0 ? 0 : math.max(0, 1 - valeur / cible);
  static double _exces(double valeur, double cible) => cible <= 0 ? 0 : math.max(0, valeur / cible - 1);

  double _coutDuRepas(_Choix m, int place) {
    final type = typeDe(place), r = m.plat;
    var c = r.agrement + (m.complement?.agrement ?? 0) * .5 + (m.part - 1).abs() * 3;
    // Satiété : ni un repas qui laisse sur sa faim, ni un repas trop lourd.
    final cible = profil.besoinKcal * partsDuJour[type]!;
    c += 90 * _carre(math.max(0, (m.kcal / cible - 1).abs() - .12));
    final proteines = profil.proteinesG * partsDuJour[type]!;
    c += 60 * _carre(_manque(m.proteines, proteines * .8));
    if (type != TypeRepas.petitDejeuner) c += 5 * _manque(m.legumes, 130);
    // Le temps : celui du profil en semaine, une demi-heure de plus le week-end.
    final libre = profil.tempsMaxMinutes + (place ~/ 3 >= 5 ? 30 : 0);
    c += .22 * math.max(0, m.minutes - libre);
    final complement = m.complement;
    if (complement != null) {
      c += 1.5; // un plat qui suffit reste seul
      if (complement.feculent != null && complement.feculent == r.feculent) c += 7;
      if (complement.recette.role == RoleRecette.soupe && r.style == 'soupe') c += 20;
      c += complement.recette.pays == r.recette.pays || complement.recette.cuisine == r.recette.cuisine ? -2 : 9;
      if (complement.recette.role == RoleRecette.dessert && place ~/ 3 < 5) c += 6; // le dessert : plutôt le week-end
    }
    return c;
  }

  double _coutDuJour(_Choix a, _Choix b, _Choix d) {
    final kcal = a.kcal + b.kcal + d.kcal, proteines = a.proteines + b.proteines + d.proteines;
    final objectif = profil.objectif;
    var c = 1500 * _carre(math.max(0, (kcal / profil.besoinKcal - 1).abs() - .03));
    // Un muscle se construit, ou se garde pendant un régime, avec des protéines tous les jours.
    final strict = ProfilNutritionnel.proteinesParKg.containsKey(objectif);
    c += (strict ? 1600 : 500) * _carre(_manque(proteines, profil.proteinesG.toDouble()));
    c += 40 * _carre(_exces(proteines, profil.proteinesG * 1.5));
    c += 60 * _carre(_exces(a.lipides + b.lipides + d.lipides, profil.lipidesG * 1.15));
    c += 70 * _carre(_manque(a.fibres + b.fibres + d.fibres, fibresParJour));
    if (objectif == Objectif.glycemie) {
      c += 300 * _carre(_exces(a.glucides + b.glucides + d.glucides, profil.glucidesG.toDouble()));
      for (final m in [a, b, d]) {
        c += 6 * _manque(m.fibres, m.glucides / 8); // des glucides accompagnés de fibres
      }
    }
    return c;
  }

  /// Rien qui se répète d'un repas à l'autre ni d'un jour à l'autre : c'est ce qui lasse.
  double _coutDeLaVariete(List<_Choix> s) {
    var c = 0.0;
    for (var i = 0; i < s.length; i++) {
      final m = s[i], matin = i % 3 == 0;
      for (var k = i + 1; k < s.length; k++) {
        if (identical(s[k].plat, m.plat)) c += (matin ? 8 : 45) + (k - i <= 3 ? 12 : 0);
        if (m.complement != null && identical(s[k].complement, m.complement)) c += 10;
      }
      if (matin) continue;
      // Le repas principal suivant (ce soir, ou demain midi), puis le même repas demain.
      final suivant = i % 3 == 1 ? i + 1 : i + 2;
      if (suivant < s.length) {
        final n = s[suivant];
        if (m.plat.famille != null && m.plat.famille == n.plat.famille) c += 7;
        if (m.plat.feculent != null && m.plat.feculent == n.plat.feculent) c += 6;
        if (m.plat.style != null && m.plat.style == n.plat.style) c += 6;
      }
      if (i + 3 < s.length) {
        final n = s[i + 3];
        if (m.forme == n.forme) c += 3; // pas « plat + salade » tous les midis
        if (m.plat.famille != null && m.plat.famille == n.plat.famille) c += 3;
        if (m.plat.style != null && m.plat.style == n.plat.style) c += 4;
      }
    }
    return c;
  }

  /// Le frigo, repas par repas : chaque plat prend ce qu'il faut dans le lot le plus pressé encore bon.
  /// Un aliment jeté coûte cher, un aliment utilisé rapporte. Ce qu'il a donné est noté dans [_sortis].
  double _frigo(List<_Choix> s) {
    if (reserve.isEmpty) return 0;
    final reste = [for (final r in reserve) r.grammes];
    var utilise = 0.0;
    for (var i = _premierJour * 3; i < s.length; i++) {
      final jour = i ~/ 3, m = s[i];
      for (final f in [m.plat, ?m.complement]) {
        for (final (ingredient, g) in f.usages) {
          var besoin = g * m.part * profil.nbPersonnes;
          for (final k in _lots[ingredient]!) {
            if (besoin <= 0) break;
            final limite = reserve[k].jourLimite;
            if (limite != null && limite < jour) continue;
            final pris = math.min(besoin, reste[k]);
            reste[k] -= pris;
            besoin -= pris;
            utilise += pris * _valeurs[k];
          }
        }
      }
    }
    var jete = 0.0;
    for (var k = 0; k < reserve.length; k++) {
      if (reserve[k].jourLimite case final l? when l <= 6) jete += reste[k] * _valeurs[k];
      _sortis[k] = reserve[k].grammes - reste[k];
    }
    return 8 * jete - 1.5 * utilise;
  }

  /// Le ticket de caisse de la semaine, comme la liste de courses le calcule : les besoins des 21 repas
  /// additionnés, moins ce qui sort du frigo, en conditionnements entiers (3 ml de moutarde = un pot).
  double _panier(List<_Choix> s) {
    _besoins.fillRange(0, _besoins.length, 0);
    for (final m in s) {
      final n = m.part * profil.nbPersonnes;
      for (final (k, g) in m.plat.achats) {
        _besoins[k] += g * n;
      }
      for (final (k, g) in m.complement?.achats ?? const <(int, double)>[]) {
        _besoins[k] += g * n;
      }
    }
    for (var k = 0; k < reserve.length; k++) {
      if (_rangs[reserve[k].ingredient] case final rang?) _besoins[rang] -= _sortis[k];
    }
    var total = 0.0;
    for (var k = 0; k < _besoins.length; k++) {
      if (_besoins[k] > 1e-6) total += _tarifs[k](_besoins[k]);
    }
    return total;
  }

  double _coutDeLaSemaine(List<_Choix> s) {
    var pays = 0, desserts = 0;
    final familles = <String, int>{};
    for (var i = 0; i < s.length; i++) {
      final m = s[i];
      if (m.plat.duPays) pays++;
      if (m.complement?.recette.role == RoleRecette.dessert) desserts++;
      final f = m.plat.famille;
      if (i % 3 != 0 && f != null) familles[f] = (familles[f] ?? 0) + 1;
    }
    var c = 32.0 * math.max(0, _ciblePays - pays);
    if (desserts > 2) c += 10 * (desserts - 2);
    // Repères d'équilibre sur la semaine : du poisson deux fois, des légumes secs deux fois, peu de viande rouge.
    int manque(String f, int n) => plats[TypeRepas.dejeuner]!.any((x) => x.famille == f) ? math.max(0, n - (familles[f] ?? 0)) : 0;
    c += 9.0 * manque('poisson', 2) + 7.0 * manque('légumineuse', 2);
    c += 6.0 * math.max(0, (familles['viande rouge'] ?? 0) - 3);
    for (final n in familles.values) {
      if (n > 4) c += 5 * (n - 4);
    }
    c += _frigo(s);
    final budget = profil.budgetHebdoDT ?? 0;
    if (budget > 0) c += 1000 * _exces(_panier(s), budget * .98);
    return c;
  }

  /// [n] recettes à montrer à l'IA : celles qui servent le mieux ce profil, en gardant la part du pays.
  List<Fiche> selection(Iterable<Fiche> fiches, int n) {
    final strict = ProfilNutritionnel.proteinesParKg.containsKey(profil.objectif);
    double note(Fiche f) =>
        f.agrement - (strict ? 60 * f.nutriments.proteines / math.max(200, f.kcal) : 0) - (f.presse ? 8 : f.usages.length * .8);
    final tries = [...fiches]..sort((a, b) => note(a).compareTo(note(b)));
    final duPays = tries.where((f) => f.duPays).take(n * profil.partPays ~/ 100);
    return [...duPays, ...tries.where((f) => !f.duPays).take(n - duPays.length)];
  }

  // ---------------------------------------------------------------- La recherche

  /// Les 21 repas, du lundi matin au dimanche soir. [souhaites] : la proposition de l'IA, gardée
  /// tant qu'elle respecte les besoins ; un plat absent des recettes sûres y est ignoré.
  List<Menu> composer({List<Menu?>? souhaites, int essais = 14000}) {
    for (final t in TypeRepas.values) {
      if (plats[t]!.isEmpty) throw AucunPlat(t);
    }
    final voulus = [for (var i = 0; i < 21; i++) _voulu(souhaites?.elementAtOrNull(i), i)];
    final recettesVoulues = [for (final v in voulus) v?.plat.recette];
    var semaine = [for (var i = 0; i < 21; i++) voulus[i] ?? _Choix(_tirer(plats[typeDe(i)]!), null, 1)];
    var cout = _cout(semaine, recettesVoulues);
    var meilleure = semaine, meilleur = cout;
    // Recuit simulé : au début on accepte de reculer un peu pour sortir d'une semaine moyenne.
    for (var n = 0; n < essais; n++) {
      final temperature = 25 * math.pow(.004, n / essais);
      final essai = _modifier(semaine);
      final c = _cout(essai, recettesVoulues);
      if (c <= cout || _hasard.nextDouble() < math.exp((cout - c) / temperature)) {
        semaine = essai;
        cout = c;
        if (c < meilleur) {
          meilleur = c;
          meilleure = essai;
        }
      }
    }
    return [for (final m in meilleure) m.menu];
  }

  _Choix? _voulu(Menu? m, int place) {
    final f = m == null ? null : _fiches[m.plat];
    if (f == null || !plats[typeDe(place)]!.contains(f)) return null;
    final c = _fiches[m!.complement];
    return _Choix(f, c != null && complements.contains(c) && place % 3 != 0 ? c : null, m.part);
  }

  T _tirer<T>(List<T> l) => l[_hasard.nextInt(l.length)];

  List<_Choix> _modifier(List<_Choix> s) {
    final l = List.of(s), i = _hasard.nextInt(21), m = l[i];
    switch (_hasard.nextInt(10)) {
      case 0 || 1 || 2 || 3 || 4:
        l[i] = _Choix(_tirer(plats[typeDe(i)]!), m.complement, m.part);
      case 5 || 6 when i % 3 != 0 && complements.isNotEmpty:
        l[i] = _Choix(m.plat, m.complement != null && _hasard.nextBool() ? null : _tirer(complements), m.part);
      case 7:
        // Échanger deux repas du même genre : mardi midi contre jeudi soir.
        final k = i % 3 == 0 ? 3 * _hasard.nextInt(7) : 3 * _hasard.nextInt(7) + 1 + _hasard.nextInt(2);
        final t = typeDe(k);
        if (plats[t]!.contains(m.plat) && plats[typeDe(i)]!.contains(l[k].plat)) {
          l[i] = l[k];
          l[k] = m;
        }
      default:
        l[i] = _Choix(m.plat, m.complement, _tirer(_parts));
    }
    return l;
  }

  /// Le meilleur complément et la meilleure taille d'assiette pour le plat de cette place, sans
  /// toucher aux 20 autres repas (plat remplacé, profil modifié). [plat] n'a pas besoin d'être dans [plats].
  Menu ajuster(int place, List<Menu> semaine) {
    final s = [for (final m in semaine) _Choix(_ficheDe(m.plat), m.complement == null ? null : _ficheDe(m.complement!), m.part)];
    final plat = s[place].plat;
    _Choix? meilleur;
    var minimum = double.infinity;
    for (final complement in [null, if (place % 3 != 0) ...complements]) {
      if (identical(complement, plat)) continue;
      for (final part in _parts) {
        final essai = s[place] = _Choix(plat, complement, part);
        final c = _cout(s, null);
        if (c < minimum) {
          minimum = c;
          meilleur = essai;
        }
      }
    }
    return meilleur!.menu;
  }

  Fiche _ficheDe(Recette r) => _fiche(r, const []);

  /// Les plats qui vont le mieux à cette place de la semaine, le meilleur d'abord.
  List<Recette> remplacants(int place, List<Menu> semaine, int n) {
    final s = [for (final m in semaine) _Choix(_ficheDe(m.plat), m.complement == null ? null : _ficheDe(m.complement!), m.part)];
    final actuel = s[place].plat;
    final notes = <(double, Fiche)>[];
    for (final f in plats[typeDe(place)]!) {
      if (identical(f, actuel)) continue;
      var minimum = double.infinity;
      for (final part in _parts) {
        s[place] = _Choix(f, null, part);
        minimum = math.min(minimum, _cout(s, null));
      }
      notes.add((minimum, f));
    }
    notes.sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final (_, f) in notes.take(n)) f.recette];
  }
}

/// Aucun plat sûr pour ce repas.
class AucunPlat implements Exception {
  AucunPlat(this.type);
  final TypeRepas type;
}

/// Ce que le nutritionniste regarde dans une recette, calculé une fois.
class Fiche {
  Fiche(this.recette, {this.achats = const [], required this.duPays, required this.agrement, this.usages = const [], this.presse = false})
      : kcal = recette.kcalParPortion.toDouble(),
        nutriments = recette.nutriments,
        legumes = _grammes(recette, (i) => i.rayon == 'Fruits et légumes' && !_pasUnLegume.hasMatch(i.id)),
        famille = _famille(recette),
        feculent = _feculent(recette),
        style = _style(recette);

  final Recette recette;
  /// Ce qu'une portion demande d'acheter : (rang de l'ingrédient, grammes).
  final List<(int, double)> achats;
  final bool duPays;
  final double agrement;

  /// Les ingrédients de la recette qui attendent à la maison, en grammes par portion.
  final List<(Ingredient, double)> usages;

  /// Elle utilise un aliment à finir dans les trois jours.
  final bool presse;
  final double kcal;
  final Nutriments nutriments;

  /// Grammes de légumes par portion.
  final double legumes;

  /// D'où viennent surtout les protéines : volaille, viande rouge, poisson, œuf, légumineuse, fromage.
  final String? famille;

  /// Riz, pâtes, semoule, pain, pomme de terre… le féculent le plus présent.
  final String? feculent;

  /// Soupe, sandwich, couscous, curry… ce qui donne l'impression de « manger encore pareil ».
  final String? style;

  static final _pasUnLegume = RegExp(r'pomme|patate|banane|datte|orange|citron|fraise|figue|raisin|mangue|poire|kiwi|melon|pasteque|grenade|ananas|ail$|persil|menthe|coriandre|basilic|aneth');
  static final _legumineuse = RegExp(r'lentille|pois-c|feve|haricots|tofu|tempeh|petits-pois');
  static final _rouge = RegExp(r'agneau|boeuf|viande|merguez|saucisse|porc');
  static const _feculents = {
    'riz': r'^riz|nouilles-riz|farine-de-riz',
    'pâtes': r'penne|spaghetti|macaroni|lasagne|vermicelle|nouilles$|langues-oiseau|cappeletti',
    'semoule': r'couscous|semoule|boulgour|quinoa',
    'pain': r'^pain|baguette|tortilla|pate-pizza|brick',
    'pomme de terre': r'pomme-de-terre|pommes-de-terre|patate|banane-plantain',
  };
  static final _motifsFeculents = {for (final MapEntry(:key, :value) in _feculents.entries) key: RegExp(value)};
  static final _styles = RegExp(r'couscous|curry|soupe|chorba|risotto|pizza|tacos?|burrito|sandwich|burger|wrap|ojja|shakshouka|chakchouka|tajine|tagine|omelette|frittata|gratin|brochettes?|chili|biryani|ramen|pad|salade|mar[qk]a|masala|dal', caseSensitive: false);
  static const _synonymes = {'chorba': 'soupe', 'shakshouka': 'ojja', 'chakchouka': 'ojja', 'tagine': 'tajine', 'frittata': 'omelette', 'marka': 'marqa', 'masala': 'curry', 'dal': 'curry', 'taco': 'tacos', 'wrap': 'sandwich', 'burger': 'sandwich', 'burrito': 'tacos'};

  static double _grammes(Recette r, bool Function(Ingredient) garder) {
    var g = 0.0;
    for (final l in r.lignes) {
      if (garder(l.ingredient)) g += l.ingredient.grammes(l.quantite, l.unite);
    }
    return g / r.portions;
  }

  static String? _famille(Recette r) {
    final apports = <String, double>{};
    for (final l in r.lignes) {
      final i = l.ingredient;
      final f = switch (i.categorie) {
        'viande' => _rouge.hasMatch(i.id) ? 'viande rouge' : 'volaille',
        'poisson' || 'fruitsDeMer' => 'poisson',
        'oeuf' => 'œuf',
        'laitier' => 'fromage',
        _ => _legumineuse.hasMatch(i.id) ? 'légumineuse' : null,
      };
      if (f == null) continue;
      apports[f] = (apports[f] ?? 0) + i.nutriments.proteines * i.grammes(l.quantite, l.unite) / 100 / r.portions;
    }
    if (apports.isEmpty) return null;
    final premier = apports.entries.reduce((a, b) => a.value >= b.value ? a : b);
    return premier.value >= 5 ? premier.key : null;
  }

  static String? _feculent(Recette r) {
    String? choix;
    var max = 30.0; // moins de 30 g par personne : ce n'est pas la base du plat
    for (final MapEntry(:key, :value) in _motifsFeculents.entries) {
      final g = _grammes(r, (i) => value.hasMatch(i.id));
      if (g > max) (choix, max) = (key, g);
    }
    return choix;
  }

  static String? _style(Recette r) {
    if (r.role == RoleRecette.soupe) return 'soupe';
    final m = _styles.firstMatch(r.titre)?.group(0)?.toLowerCase();
    return m == null ? null : _synonymes[m] ?? m;
  }
}

class _Choix {
  _Choix(this.plat, this.complement, this.part)
      : kcal = (plat.kcal + (complement?.kcal ?? 0)) * part,
        proteines = (plat.nutriments.proteines + (complement?.nutriments.proteines ?? 0)) * part,
        glucides = (plat.nutriments.glucides + (complement?.nutriments.glucides ?? 0)) * part,
        lipides = (plat.nutriments.lipides + (complement?.nutriments.lipides ?? 0)) * part,
        fibres = (plat.nutriments.fibres + (complement?.nutriments.fibres ?? 0)) * part,
        legumes = (plat.legumes + (complement?.legumes ?? 0)) * part,
        minutes = plat.recette.tempsPreparationMin + (complement?.recette.tempsPreparationMin ?? 0) * .5;

  final Fiche plat;
  final Fiche? complement;
  final double part;
  final double kcal, proteines, glucides, lipides, fibres, legumes, minutes;

  /// La forme du repas : seul, avec une salade, avec une soupe…
  RoleRecette? get forme => complement?.recette.role;

  Menu get menu => Menu(plat.recette, complement: complement?.recette, part: part);
}
