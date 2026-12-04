import 'package:flutter/material.dart';

import '../theme/couleurs.dart';
import '../theme/theme.dart';
import '../theme/typographie.dart';
import 'boutons.dart';
import 'coulee.dart';

/// Gabarit commun : coulée avec titre, contenu qui défile, action en bas.
class EcranGlacure extends StatelessWidget {
  const EcranGlacure({
    super.key,
    required this.teinte,
    required this.titre,
    required this.children,
    this.sousTitre,
    this.retour = false,
    this.onRetour,
    this.finEntete,
    this.sousEntete,
    this.pied = const [],
    this.tailleTitre = 34,
    this.basLibre = 20,
    this.defilement,
  });

  final Teinte teinte;
  final String titre;
  final Widget? sousTitre;
  final List<Widget> children;
  final bool retour;
  final VoidCallback? onRetour;

  /// À droite du bouton retour (avancement, action).
  final Widget? finEntete;

  /// Sous le titre, dans la coulée.
  final Widget? sousEntete;
  final List<Widget> pied;
  final double tailleTitre;

  /// Place laissée sous le contenu (barre flottante).
  final double basLibre;
  final ScrollController? defilement;

  @override
  Widget build(BuildContext context) => Material(
        color: Couleurs.email,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                controller: defilement,
                padding: EdgeInsets.only(bottom: basLibre),
                children: [
                  _entete(),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Espaces.marge),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 14, children: children),
                  ),
                ],
              ),
            ),
            if (pied.isNotEmpty) PiedFixe(children: pied),
          ],
        ),
      );

  Widget _entete() => Coulee(
        teinte: teinte,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (retour || finEntete != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 14, 0),
                child: Row(
                  spacing: 10,
                  children: [
                    if (retour) BoutonRetour(sur: teinte, onPressed: onRetour),
                    if (finEntete != null) Expanded(child: finEntete!) else const Spacer(),
                  ],
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(24, retour || finEntete != null ? 8 : 26, 24, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  Semantics(
                    header: true,
                    child: Text(titre, style: Textes.titre(tailleTitre, couleur: teinte.texte)),
                  ),
                  if (sousTitre != null)
                    DefaultTextStyle(style: Textes.texte(16, couleur: teinte.texte), child: sousTitre!),
                  ?sousEntete,
                ],
              ),
            ),
          ],
        ),
      );
}
