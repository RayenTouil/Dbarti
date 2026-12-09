import 'package:flutter/material.dart';

import '../theme/couleurs.dart';
import '../theme/typographie.dart';
import 'assiette.dart';

/// Logo de Dbarti : une assiette émaillée miel au filet peint, un « d » brun au centre,
/// sur fond cobalt. Dessiné avec les émaux de l'application : il sert d'icône (rendue en PNG
/// par test/logo_test.dart) et ouvre l'introduction.
class LogoDbarti extends StatelessWidget {
  const LogoDbarti({super.key, required this.taille, this.fond = true, this.part = .74});
  final double taille;

  /// Sans fond : le premier plan de l'icône adaptative Android (son fond est [couleurFond]).
  final bool fond;

  /// Part de la taille occupée par l'assiette (plus petite dans la zone sûre de l'icône adaptative).
  final double part;

  static const couleurFond = Couleurs.cobalt;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Dbarti',
        image: true,
        excludeSemantics: true,
        child: SizedBox.square(
          dimension: taille,
          child: ColoredBox(
            color: fond ? couleurFond : Colors.transparent,
            child: Center(child: AssietteDbarti(taille: taille * part)),
          ),
        ),
      );
}

/// L'assiette du logo, seule (elle s'anime dans l'introduction).
class AssietteDbarti extends StatelessWidget {
  const AssietteDbarti({super.key, required this.taille});
  final double taille;

  @override
  Widget build(BuildContext context) => Assiette(
        teinte: Teinte.miel,
        taille: taille,
        child: Padding(
          padding: EdgeInsets.only(bottom: taille * .054),
          child: Text(
            'd',
            textScaler: TextScaler.noScaling,
            style: Textes.titre(taille * .54, couleur: Couleurs.brun, hauteur: 1),
          ),
        ),
      );
}
