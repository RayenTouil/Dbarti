import 'package:flutter/foundation.dart';

import '../donnees/base_de_donnees.dart';
import '../modeles/article_course.dart';
import '../modeles/catalogue.dart';
import '../modeles/enumerations.dart';
import '../modeles/frigo.dart';
import '../modeles/ingredient.dart';
import '../modeles/ligne_ingredient.dart';
import '../modeles/liste_courses.dart';
import '../modeles/recette.dart';
import '../modeles/referentiel.dart';
import '../outils/horloge.dart';
import 'nutritionniste.dart';
import 'service_authentification.dart';

/// Une recette qu'on peut faire avec ce qu'il y a à la maison.
typedef IdeeFrigo = ({Recette recette, int auFrigo, int ingredients, bool sauveUnAliment});

/// «contrôleur» ServiceFrigo — « Mon frigo » : ce qu'il y a à la maison, rangé par les courses,
/// vidé par la cuisine, et utilisé par le planning pour ne rien jeter.
class ServiceFrigo extends ChangeNotifier {
  ServiceFrigo(this._base, this._auth, this._referentiel) {
    _auth.addListener(_suivreLeCompte);
    _suivreLeCompte();
  }

  final BaseDeDonnees _base;
  final ServiceAuthentification _auth;
  final Referentiel _referentiel;

  Frigo _frigo = Frigo();
  String? _compte;
  Future<void> _pret = Future.value();
  bool _charge = true;

  Frigo get frigo => _frigo;

  /// Le frigo du compte est relu (connexion, autre téléphone).
  Future<void> get pret => _charge ? Future.value() : _pret;

  Catalogue? get _catalogue => _auth.utilisateurCourant?.profil?.enseigne?.catalogue;

  void _suivreLeCompte() {
    final id = _auth.utilisateurCourant?.id;
    if (id == _compte) return;
    _compte = id;
    _frigo = Frigo();
    _charge = id == null;
    if (id != null) _pret = _charger(id);
  }

  Future<void> _charger(String id) async {
    try {
      final j = await _base.lire(BaseDeDonnees.frigo, id);
      if (_compte == id && j != null) _frigo = Frigo.depuisJson(j, _referentiel);
    } on Object {
      // pas encore de frigo pour ce compte
    }
    if (_compte == id) _charge = true;
    notifyListeners();
  }

  Future<void> _enregistrer() async {
    final id = _compte;
    if (id != null) await _base.enregistrer(BaseDeDonnees.frigo, id, _frigo.versJson());
    notifyListeners();
  }

  double valeur(Ingredient i) => Frigo.valeurParGramme(i, _catalogue);

  // ---------------------------------------------------------------- Ajouter, modifier, retirer

  Future<ArticleFrigo> ajouter(Ingredient i, double quantite, String unite,
      {Rangement? rangement, DateTime? limite, bool limiteChoisie = false}) async {
    await pret;
    final a = _frigo.ajouter(i, quantite, unite, rangement: rangement, limite: limite, limiteChoisie: limiteChoisie);
    await _enregistrer();
    return a;
  }

  Future<void> modifier(ArticleFrigo a, {double? quantite, Rangement? rangement, DateTime? limite, bool sansLimite = false}) async {
    if (quantite != null) a.quantite = quantite;
    if (rangement != null && rangement != a.rangement) {
      a.rangement = rangement;
      // Au congélateur, l'aliment gagne des semaines ; ressorti, il repart pour quelques jours.
      a.limite = Frigo.limitePour(a.ingredient, rangement, maintenant());
    }
    if (limite != null || sansLimite) a.limite = limite;
    await _enregistrer();
  }

  /// Fini (mangé, utilisé ailleurs) ou jeté : jeté compte dans le bilan du mois.
  Future<void> retirer(ArticleFrigo a, {bool jete = false}) async {
    _frigo.retirer(a, jete: jete, valeurDT: jete ? a.grammes * valeur(a.ingredient) : 0);
    await _enregistrer();
  }

  /// Un article des courses est coché : ce qu'on rapporte (des paquets entiers) entre à la maison.
  /// Viande, poisson ou pain prévus après leur date au frigo vont directement au congélateur.
  Future<ArticleFrigo> rangerAchat(ArticleCourse article, ListeCourses liste) async {
    await pret;
    final i = article.ingredient;
    var rangement = Rangement.pour(i);
    final derniere = liste.derniereUtilisation(i);
    final limite = Frigo.limitePour(i, rangement, maintenant());
    if (rangement == Rangement.frigo && derniere != null && limite != null && derniere.isAfter(limite) && Frigo.seCongele(i)) {
      rangement = Rangement.congelateur;
    }
    final a = _frigo.ajouter(i, liste.quantiteAchetee(article), article.unite, rangement: rangement);
    await _enregistrer();
    return a;
  }

  /// « Je ne l'ai pas » : l'ingrédient sort du frigo.
  Future<void> retirerTout(Ingredient i) async {
    await pret;
    _frigo.retirerTout(i);
    await _enregistrer();
  }

  /// Tout ce qui reste sur la liste vient d'être acheté.
  Future<int> rangerListe(ListeCourses liste) async {
    var n = 0;
    for (final a in liste.articles) {
      if (a.dejaALaMaison) continue;
      await rangerAchat(a, liste);
      n++;
    }
    return n;
  }

  /// Le plat est prêt : ses ingrédients sortent du frigo. Renvoie le nombre d'ingrédients pris.
  Future<int> cuisiner(Iterable<LigneIngredient> lignes) async {
    await pret;
    final grammes = <Ingredient, double>{};
    for (final l in lignes) {
      grammes[l.ingredient] = (grammes[l.ingredient] ?? 0) + l.ingredient.grammes(l.quantite, l.unite);
    }
    final pris = _frigo.consommer(grammes, valeur);
    await _enregistrer();
    return pris.length;
  }

  // ---------------------------------------------------------------- Ce que les autres écrans en font

  List<ArticleFrigo> aFinirVite() => _frigo.aFinirVite(maintenant());

  /// Ce qui attend à la maison, pour la semaine qui commence [lundi] : le nutritionniste
  /// place les aliments pressés avant leur date. Un aliment dépassé n'est jamais proposé.
  List<Reserve> reserve(DateTime lundi) {
    final aujourdhui = maintenant();
    return [
      for (final a in _frigo.articles)
        if ((a.joursRestants(aujourdhui) ?? 0) >= 0 && a.grammes > 0)
          Reserve(a.ingredient, a.grammes, jourLimite: a.limite == null ? null : jourSeul(a.limite!).difference(jourSeul(lundi)).inDays),
    ];
  }

  /// Grammes de cet ingrédient à la maison, encore bons.
  double grammesDe(Ingredient i) => _frigo.grammesDe(i, maintenant());

  /// Que cuisiner avec ce qu'il y a ? Les plats sûrs qui utilisent le plus d'ingrédients du frigo,
  /// d'abord ceux qui sauvent un aliment pressé. Le sel, l'huile et les épices ne comptent pas.
  List<IdeeFrigo> idees(Iterable<Recette> sures, {int n = 4}) {
    if (_frigo.estVide) return const [];
    final presses = {for (final a in aFinirVite()) a.ingredient};
    final idees = <(double, IdeeFrigo)>[];
    for (final r in sures) {
      if (!r.estPlatPrincipal && r.role != RoleRecette.petitDejeuner) continue;
      final comptees = [
        for (final l in r.lignes)
          if (l.ingredient.rayon != 'Épicerie' || l.ingredient.grammes(l.quantite, l.unite) / r.portions >= 25) l,
      ];
      if (comptees.isEmpty) continue;
      final auFrigo = comptees.where((l) => grammesDe(l.ingredient) > 0).length;
      final sauve = comptees.any((l) => presses.contains(l.ingredient));
      final part = auFrigo / comptees.length;
      if (auFrigo == 0 || (part < .5 && !sauve)) continue;
      idees.add((part + (sauve ? 1 : 0), (recette: r, auFrigo: auFrigo, ingredients: comptees.length, sauveUnAliment: sauve)));
    }
    idees.sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final (_, i) in idees.take(n)) i];
  }

  @override
  void dispose() {
    _auth.removeListener(_suivreLeCompte);
    super.dispose();
  }
}
