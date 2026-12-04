import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../modeles/enumerations.dart';
import '../theme/couleurs.dart';

/// Icônes des appareils de l'écran 09 (le four est dessiné, comme dans le prototype).
Widget iconeEquipement(TypeEquipement t, {double taille = 22, Color couleur = Couleurs.brun}) => switch (t) {
      TypeEquipement.plaque => Icon(LucideIcons.flame, size: taille, color: couleur),
      TypeEquipement.casserole => Icon(LucideIcons.cookingPot, size: taille, color: couleur),
      TypeEquipement.poele => Icon(LucideIcons.eggFried, size: taille, color: couleur),
      TypeEquipement.four => SizedBox(width: taille, height: taille, child: CustomPaint(painter: _Four(couleur))),
      TypeEquipement.microOndes => Icon(LucideIcons.microwave, size: taille, color: couleur),
      TypeEquipement.mixeur => Icon(LucideIcons.blender, size: taille, color: couleur),
      TypeEquipement.robotCuiseur => Icon(LucideIcons.chefHat, size: taille, color: couleur),
      TypeEquipement.friteuseAAir => Icon(LucideIcons.wind, size: taille, color: couleur),
      TypeEquipement.cocotteMinute => Icon(LucideIcons.soup, size: taille, color: couleur),
    };

class _Four extends CustomPainter {
  _Four(this.couleur);
  final Color couleur;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    final p = Paint()
      ..color = couleur
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawRRect(RRect.fromLTRBR(3 * s, 3 * s, 21 * s, 21 * s, Radius.circular(2 * s)), p);
    canvas.drawLine(Offset(3 * s, 8 * s), Offset(21 * s, 8 * s), p);
    canvas.drawRRect(RRect.fromLTRBR(7 * s, 11 * s, 17 * s, 18 * s, Radius.circular(1 * s)), p);
    canvas.drawPoints(PointMode.points, [Offset(7 * s, 5.5 * s), Offset(10 * s, 5.5 * s)], p);
  }

  @override
  bool shouldRepaint(_Four old) => old.couleur != couleur;
}
