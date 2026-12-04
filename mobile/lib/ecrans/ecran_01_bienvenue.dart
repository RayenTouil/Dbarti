// Écran 01 — Bienvenue : trois plats sur la glaçure, et trois entrées possibles.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../composants/assiette.dart';
import '../composants/boutons.dart';
import '../composants/coulee.dart';
import '../composants/mouvement.dart';
import '../donnees/depot_donnees.dart';
import '../theme/couleurs.dart';
import '../theme/theme.dart';
import '../theme/typographie.dart';
import 'coquille_onglets.dart';
import 'ecran_02_inscription.dart';
import 'ecran_03_connexion.dart';

class EcranBienvenue extends StatelessWidget {
  const EcranBienvenue({super.key});

  void _ouvrir(BuildContext context, Widget ecran) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ecran));

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _plats(context),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Espaces.marge, 14, Espaces.marge, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        Text('La semaine de toute la famille, prête à cuisiner.', style: Textes.titre(29)),
                        Text('21 repas et la liste de courses en dinars.',
                            style: Textes.texte(16, couleur: Couleurs.doux)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            PiedFixe(children: [
              Bouton(libelle: 'Créer un compte', onPressed: () => _ouvrir(context, const EcranInscription())),
              Wrap(
                alignment: WrapAlignment.spaceAround,
                spacing: 16,
                children: [
                  Lien(libelle: 'J’ai un compte', onPressed: () => _ouvrir(context, const EcranConnexion())),
                  Lien(libelle: 'Voir les recettes', onPressed: () => _ouvrir(context, const CoquilleVisiteur())),
                ],
              ),
            ]),
          ],
        ),
      );

  Widget _plats(BuildContext context) {
    final depot = context.read<DepotDonnees>();
    final u = MediaQuery.sizeOf(context).width / 390; // tailles du dessin : écran de 390 dp
    Widget plat(String id, Teinte t, double taille) => Roule(child: Plat(recette: depot.recette(id), teinte: t, taille: taille * u));
    return Coulee(
      teinte: Teinte.vert,
      gouttes: const [40, 88, 30, 64, 22, 52],
      depasse: 112,
      child: SizedBox(
        height: 462 * u,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              left: 26,
              top: 18,
              child: Text('Dbarti', style: Textes.titre(58, couleur: Colors.white), textScaler: TextScaler.noScaling),
            ),
            Positioned(left: 60 * u, top: 84 * u, child: plat('r-ojja', Teinte.miel, 270)),
            Positioned(left: -62 * u, top: 268 * u, child: plat('r-salade-pois-chiches', Teinte.cobalt, 160)),
            Positioned(left: 280 * u, top: 278 * u, child: plat('r-riz-au-lait', Teinte.blanc, 156)),
          ],
        ),
      ),
    );
  }
}
