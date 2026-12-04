import 'package:flutter/material.dart';

import 'couleurs.dart';

/// Bagel Fat One pour les titres et les grands nombres, Rubik pour le texte.
/// Les deux polices sont embarquées dans assets/polices : l'application marche hors ligne.
abstract final class Textes {
  static TextStyle titre(double taille, {Color couleur = Couleurs.brun, double hauteur = 1.08}) =>
      TextStyle(fontFamily: 'BagelFatOne', fontSize: taille, color: couleur, height: hauteur);

  /// Rubik est une police variable : la graisse passe par l'axe « wght ».
  static TextStyle texte(double taille, {bool fort = false, Color couleur = Couleurs.brun, double hauteur = 1.4}) =>
      TextStyle(
        fontFamily: 'Rubik',
        fontSize: taille,
        fontWeight: fort ? FontWeight.w500 : FontWeight.w400,
        fontVariations: [FontVariation('wght', fort ? 500 : 400)],
        color: couleur,
        height: hauteur,
      );

  static final titreEcran = titre(34);
  static final corps = texte(15);
  static final corpsFort = texte(15, fort: true);
  static final doux = texte(15, couleur: Couleurs.doux);
  static final aide = texte(13.5, couleur: Couleurs.doux);
  static final bouton = texte(17, fort: true, hauteur: 1.2);
}
