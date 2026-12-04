import 'package:flutter/material.dart';

import 'couleurs.dart';
import 'typographie.dart';

/// Espacements : marges de 20 dp, multiples de 4 dp.
abstract final class Espaces {
  static const marge = 20.0;
  static const ciblePouce = 48.0; // cibles tactiles d'au moins 48 dp
  static const sousNavigation = 108.0; // place de la barre flottante
}

/// Ombre douce posée sous les blocs blancs.
const ombreBloc = [BoxShadow(color: Color(0x332B1B13), blurRadius: 18, offset: Offset(0, 12), spreadRadius: -12)];

ThemeData themeDbarti() {
  final schema = ColorScheme.fromSeed(
    seedColor: Couleurs.vert,
    primary: Couleurs.vert,
    onPrimary: Colors.white,
    secondary: Couleurs.miel,
    tertiary: Couleurs.cobalt,
    error: Couleurs.erreur,
    surface: Couleurs.email,
    onSurface: Couleurs.brun,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: schema,
    scaffoldBackgroundColor: Couleurs.email,
    fontFamily: 'Rubik',
    textTheme: TextTheme(bodyMedium: Textes.corps, bodyLarge: Textes.texte(16), bodySmall: Textes.aide),
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Couleurs.vertFonce,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      contentTextStyle: Textes.texte(15, fort: true, couleur: Colors.white),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Couleurs.email,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: Couleurs.traitFort,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(40))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Couleurs.blanc,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(34)),
      titleTextStyle: Textes.titre(23),
      contentTextStyle: Textes.doux,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Couleurs.vertFonce,
        minimumSize: const Size(Espaces.ciblePouce, Espaces.ciblePouce),
        textStyle: Textes.texte(15, fort: true),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: Couleurs.vert),
  );
}
