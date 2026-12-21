// Navigation principale : cinq onglets dans une barre flottante — Recettes, Semaine, Courses, Frigo, Profil.
// Un visiteur voit les mêmes onglets ; tout sauf les recettes demande un compte.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../composants/barre_navigation.dart';
import '../theme/couleurs.dart';
import 'ecran_12_aujourdhui.dart';
import 'ecran_16_liste_courses.dart';
import 'ecran_18_profil.dart';
import 'ecran_19_recettes.dart';
import 'ecran_20_frigo.dart';
import 'feuille_compte.dart';

export '../composants/barre_navigation.dart' show Onglet;

/// Onglet affiché ; l'accueil s'en sert pour ouvrir les courses.
class NavigationOnglets extends ChangeNotifier {
  NavigationOnglets(this._onglet);
  Onglet _onglet;
  Onglet get onglet => _onglet;

  void aller(Onglet o) {
    if (o == _onglet) return;
    _onglet = o;
    notifyListeners();
  }
}

/// Remplace toute la pile par les onglets (après connexion ou préparation de la semaine).
void allerAuxOnglets(NavigatorState navigateur, {Onglet onglet = Onglet.semaine}) => navigateur.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => CoquilleOnglets(ongletInitial: onglet)),
      (_) => false,
    );

class CoquilleOnglets extends StatelessWidget {
  const CoquilleOnglets({super.key, this.ongletInitial = Onglet.semaine});
  final Onglet ongletInitial;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => NavigationOnglets(ongletInitial),
        child: Consumer<NavigationOnglets>(
          builder: (context, nav, _) => PopScope(
            canPop: nav.onglet == Onglet.semaine,
            onPopInvokedWithResult: (aQuitte, _) {
              if (!aQuitte) nav.aller(Onglet.semaine); // retour Android : d'abord vers « Semaine »
            },
            child: _Cadre(
              onglet: nav.onglet,
              onChanged: nav.aller,
              child: switch (nav.onglet) {
                Onglet.recettes => const EcranRecettes(),
                Onglet.semaine => const EcranAujourdhui(),
                Onglet.courses => const EcranListeCourses(),
                Onglet.frigo => const EcranFrigo(),
                Onglet.profil => const EcranProfil(),
              },
            ),
          ),
        ),
      );
}

/// Sans compte : seulement les recettes. Rien n'est enregistré.
class CoquilleVisiteur extends StatelessWidget {
  const CoquilleVisiteur({super.key});

  @override
  Widget build(BuildContext context) => _Cadre(
        onglet: Onglet.recettes,
        onChanged: (o) {
          if (o != Onglet.recettes) demanderCompte(context);
        },
        child: const EcranRecettes(visiteur: true),
      );
}

class _Cadre extends StatelessWidget {
  const _Cadre({required this.onglet, required this.onChanged, required this.child});
  final Onglet onglet;
  final ValueChanged<Onglet> onChanged;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Couleurs.email,
        extendBody: true,
        body: child,
        bottomNavigationBar: BarreNavigation(onglet: onglet, onChanged: onChanged),
      );
}
