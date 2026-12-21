import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../donnees/base_de_donnees.dart';
import '../externes/service_livraison_enseigne.dart';
import '../modeles/achat.dart';
import '../modeles/article_course.dart';
import '../modeles/catalogue.dart';
import '../modeles/enumerations.dart';
import '../modeles/liste_courses.dart';
import '../modeles/planning_semaine.dart';
import '../modeles/referentiel.dart';
import 'service_authentification.dart';
import 'service_frigo.dart';

/// «contrôleur» ServiceCourses — cas « Générer la liste de courses chiffrée » (séquence 5)
/// et « Faire ses courses » (séquence 6).
class ServiceCourses extends ChangeNotifier {
  ServiceCourses(this._base, this._auth, this._livraison, this._referentiel, {ServiceFrigo? frigo}) : _frigo = frigo {
    // Le frigo change (ajout à la main, plat cuisiné) : la liste n'achète que ce qui manque.
    _frigo?.addListener(_suivreLeFrigo);
  }

  final ServiceFrigo? _frigo;
  bool _ecrit = false;

  void _suivreLeFrigo() {
    final l = _liste, f = _frigo;
    if (l == null || f == null || _ecrit) return;
    l.couvrir(f.frigo);
    notifyListeners();
  }

  final BaseDeDonnees _base;
  final ServiceAuthentification _auth;
  final ServiceLivraisonEnseigne _livraison;
  final Referentiel _referentiel;

  ListeCourses? _liste;
  String? _planningDeLaListe;
  bool _prixIndicatifs = false;
  String? _lien;

  ListeCourses? get liste => _liste;

  /// Catalogue de plus de 7 jours : les prix sont « indicatifs ».
  bool get prixIndicatifs => _prixIndicatifs;

  /// Lien à ouvrir après l'achat : site de l'enseigne (livraison) ou itinéraire (magasin).
  String? get lien => _lien;

  double get budget => _auth.utilisateurCourant?.profil?.budgetHebdoDT ?? 0;

  /// Séquence 5 : additionne les quantités des 21 repas, associe les produits du catalogue
  /// de l'enseigne, calcule le total et le reste du budget.
  Future<ListeCourses> genererListe(PlanningSemaine p) async {
    final enseigne = _auth.utilisateurCourant?.profil?.enseigne;
    final Catalogue catalogue = enseigne?.catalogue ?? p.catalogue!;
    p.catalogue ??= catalogue;
    final ancienne = _planningDeLaListe == p.id ? _liste : null;
    final liste = ListeCourses(catalogue: catalogue); // 6 : créer()
    _prixIndicatifs = !catalogue.estAJour(); // 7-8 : estAJour()
    final frigo = _frigo;
    if (frigo != null) {
      // Ce qui attend à la maison n'est pas acheté : le frigo remplace « déjà à la maison ».
      await frigo.pret;
      liste.generer(p, frigo: frigo.frigo);
    } else if (ancienne != null) {
      // Les articles « déjà à la maison » restent cochés quand la liste est recalculée.
      liste.generer(p);
      final aLaMaison = {for (final a in ancienne.articles) if (a.dejaALaMaison) a.ingredient};
      for (final a in liste.articles) {
        if (aLaMaison.contains(a.ingredient)) a.marquerDejaALaMaison();
      }
    } else {
      liste.generer(p); // 3 à 13 : ingrédients, additionner, rechercherProduit()
    }
    liste.calculerTotal(); // 14
    _liste = liste;
    _planningDeLaListe = p.id;
    await _enregistrer();
    notifyListeners();
    return liste; // 17 : articlesParRayon(), total, reste
  }

  /// Reprend la liste enregistrée si elle correspond au planning courant.
  Future<void> restaurer(PlanningSemaine p) async {
    final u = _auth.utilisateurCourant;
    if (u == null) return;
    final j = await _base.lire(BaseDeDonnees.listes, u.id);
    final catalogue = u.profil?.enseigne?.catalogue;
    if (j == null || j['planning'] != p.id || catalogue == null) return;
    _liste = ListeCourses.depuisJson(j['liste'] as Map<String, dynamic>, _referentiel, catalogue);
    _planningDeLaListe = p.id;
    _prixIndicatifs = !catalogue.estAJour();
    notifyListeners();
  }

  /// Un nouveau planning remplace l'ancien : la liste sera recalculée à l'ouverture de l'onglet.
  Future<void> oublierListe() async {
    _liste = null;
    _planningDeLaListe = null;
    final u = _auth.utilisateurCourant;
    if (u != null) await _base.supprimer(BaseDeDonnees.listes, u.id);
    notifyListeners();
  }

  /// Déconnexion : la liste reste enregistrée, mais n'est plus affichée.
  Future<void> oublierListeEnMemoire() async {
    _liste = null;
    _planningDeLaListe = null;
    _lien = null;
    notifyListeners();
  }

  /// « Déjà à la maison » (séquence 5, messages 19 à 22) : l'article est barré et retiré du total.
  /// Avec « Mon frigo », cocher range ce qu'on rapporte (des paquets entiers) dans le frigo,
  /// et décocher l'en retire : la liste suit le frigo.
  Future<void> marquerArticle(ArticleCourse a) async {
    final f = _frigo, l = _liste;
    if (f != null && l != null) {
      _ecrit = true;
      try {
        if (a.dejaALaMaison) {
          await f.retirerTout(a.ingredient);
        } else {
          await f.rangerAchat(a, l);
        }
      } finally {
        _ecrit = false;
      }
      l.couvrir(f.frigo);
    } else {
      a.marquerDejaALaMaison();
    }
    _liste?.calculerTotal(); // 21 : calculerTotal()
    await _enregistrer();
    notifyListeners();
  }

  /// Séquence 6 : crée l'achat ; en LIVRAISON, copie la liste et prépare le lien vers le site
  /// de l'enseigne ; en MAGASIN, prépare le lien d'itinéraire.
  Future<Achat> acheter(ListeCourses l, ModeAchat mode) async {
    final u = _auth.utilisateurCourant!;
    final montant = l.calculerTotal(); // 5-6 : calculerTotal()
    final achat = Achat(mode: mode, montantDT: montant, enseigne: u.profil!.enseigne!, liste: l); // 7 : créer
    final achats = await _base.lire(BaseDeDonnees.achats, u.id);
    await _base.enregistrer(BaseDeDonnees.achats, u.id, {
      'achats': [...?achats?['achats'] as List?, achat.versJson()],
    });
    if (mode == ModeAchat.livraison) {
      await Clipboard.setData(ClipboardData(text: achat.copierListe())); // 8-9 : copierListe()
      _lien = await _livraison.ouvrirPanier(l); // 10-11 : ouvrirPanier(liste)
    } else {
      _lien = achat.ouvrirEnseigne(); // 16-17 : ouvrirEnseigne()
    }
    notifyListeners();
    return achat;
  }

  /// « J'ai tout acheté » : ce qui reste sur la liste entre dans le frigo. Renvoie le nombre d'articles rangés.
  Future<int> toutRanger() async {
    final f = _frigo, l = _liste;
    if (f == null || l == null) return 0;
    _ecrit = true;
    final int n;
    try {
      n = await f.rangerListe(l);
    } finally {
      _ecrit = false;
    }
    l.couvrir(f.frigo);
    await _enregistrer();
    notifyListeners();
    return n;
  }

  @override
  void dispose() {
    _frigo?.removeListener(_suivreLeFrigo);
    super.dispose();
  }

  Future<void> _enregistrer() async {
    final u = _auth.utilisateurCourant;
    final l = _liste;
    if (u == null || l == null) return;
    await _base.enregistrer(BaseDeDonnees.listes, u.id, {'planning': _planningDeLaListe, 'liste': l.versJson()});
  }
}
