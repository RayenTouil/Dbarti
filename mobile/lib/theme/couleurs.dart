import 'package:flutter/material.dart';

/// Style « Glaçure » : des émaux de céramique. Chaque couleur a un rôle fixe.
abstract final class Couleurs {
  /// Miel — boutons d'action, matin. Le texte dessus est brun.
  static const miel = Color(0xFFF2AE33);
  static const mielFonce = Color(0xFFA8640A);
  static const mielClair = Color(0xFFFFEBC6);
  static const mielTexte = Color(0xFF5F3704);

  /// Vert cuivre — choix fait, validé, midi.
  static const vert = Color(0xFF1B7A53);
  static const vertFonce = Color(0xFF0C4A31);
  static const vertClair = Color(0xFFDDF0E3);

  /// Cobalt — soir, accès au compte.
  static const cobalt = Color(0xFF2C60C8);
  static const cobaltFonce = Color(0xFF14316F);

  /// Piment — interdit, erreur.
  static const piment = Color(0xFFD2361E);
  static const pimentFonce = Color(0xFF7E190B);
  static const erreur = Color(0xFFA5220E);
  static const erreurClair = Color(0xFFFBE3E1);

  /// Brun — texte. Émail — fond des écrans.
  static const brun = Color(0xFF2B1B13);
  static const doux = Color(0xFF62534A);
  static const email = Color(0xFFF1F6F0);
  static const blanc = Color(0xFFFFFFFF);
  static const creux = Color(0xFFDFEADF);
  static const trait = Color(0xFFE1EAE0);
  static const traitFort = Color(0xFFBFCBBF);
}

/// Une glaçure : couleur, ombre de la même couleur, et couleur du texte posé dessus.
enum Teinte {
  miel(Couleurs.miel, Couleurs.mielFonce, Couleurs.brun),
  vert(Couleurs.vert, Couleurs.vertFonce, Couleurs.blanc),
  cobalt(Couleurs.cobalt, Couleurs.cobaltFonce, Couleurs.blanc),
  piment(Couleurs.piment, Couleurs.pimentFonce, Couleurs.blanc),
  blanc(Color(0xFFFBFDF9), Color(0xFFC6D2C5), Couleurs.brun);

  const Teinte(this.couleur, this.ombre, this.texte);
  final Color couleur;
  final Color ombre;
  final Color texte;

  /// Matin, midi, soir : toujours miel, vert, cobalt.
  static const moments = [miel, vert, cobalt];
  static Teinte tour(int i) => moments[i % 3];
}
