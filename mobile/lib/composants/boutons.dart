import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/couleurs.dart';
import '../theme/theme.dart';
import '../theme/typographie.dart';

/// Bouton mat et rond. Miel = action principale ; blanc = action secondaire.
class Bouton extends StatelessWidget {
  const Bouton({super.key, required this.libelle, this.onPressed, this.teinte = Teinte.miel, this.icone, this.chargement = false});

  final String libelle;
  final VoidCallback? onPressed;
  final Teinte teinte;
  final IconData? icone;
  final bool chargement;

  @override
  Widget build(BuildContext context) {
    final actif = onPressed != null && !chargement;
    final texte = actif || chargement ? teinte.texte : Couleurs.doux;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56, minWidth: double.infinity),
      child: TextButton(
        onPressed: actif ? onPressed : null,
        style: TextButton.styleFrom(
          backgroundColor: actif || chargement ? teinte.couleur : Couleurs.creux,
          foregroundColor: texte,
          disabledForegroundColor: texte,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (chargement)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2.4, color: texte)),
              )
            else if (icone != null)
              Padding(padding: const EdgeInsets.only(right: 10), child: Icon(icone, size: 21, color: texte)),
            Flexible(child: Text(libelle, textAlign: TextAlign.center, style: Textes.bouton.copyWith(color: texte))),
          ],
        ),
      ),
    );
  }
}

/// Petit bouton rond avec une icône (retour, remplacer, plus, moins).
class BoutonRond extends StatelessWidget {
  const BoutonRond({super.key, required this.icone, required this.nom, this.onPressed, this.teinte = Teinte.blanc, this.taille = 56});

  final IconData icone;
  final String nom;
  final VoidCallback? onPressed;
  final Teinte teinte;
  final double taille;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: nom,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: teinte == Teinte.blanc ? Couleurs.creux : teinte.couleur,
          foregroundColor: teinte.texte,
          disabledBackgroundColor: Couleurs.email,
          disabledForegroundColor: Couleurs.traitFort,
          fixedSize: Size.square(taille),
          minimumSize: const Size.square(Espaces.ciblePouce),
        ),
        icon: Icon(icone, size: 22),
      );
}

/// Retour, posé sur une coulée.
class BoutonRetour extends StatelessWidget {
  const BoutonRetour({super.key, required this.sur, this.onPressed});
  final Teinte sur;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Retour',
        onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
        style: IconButton.styleFrom(
          backgroundColor: Colors.white.withValues(alpha: .24),
          foregroundColor: sur.texte,
          fixedSize: const Size.square(48),
        ),
        icon: const Icon(LucideIcons.arrowLeft, size: 23),
      );
}

/// Lien souligné (action secondaire, ex. « J'ai un compte »).
class Lien extends StatelessWidget {
  const Lien({super.key, required this.libelle, this.onPressed, this.couleur = Couleurs.vertFonce});
  final String libelle;
  final VoidCallback? onPressed;
  final Color couleur;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: onPressed,
        child: Text(
          libelle,
          textAlign: TextAlign.center,
          style: Textes.texte(15, fort: true, couleur: couleur)
              .copyWith(decoration: TextDecoration.underline, decorationColor: couleur),
        ),
      );
}

/// Pied d'écran fixe : l'action principale, toujours au même endroit (zone du pouce).
class PiedFixe extends StatelessWidget {
  const PiedFixe({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Espaces.marge, 10, Espaces.marge, 14),
        child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, spacing: 4, children: children),
        ),
      );
}
