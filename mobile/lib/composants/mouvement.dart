import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Joue une animation d'entrée une seule fois ; rien ne bouge si le téléphone demande
/// de réduire les animations.
class Entree extends StatelessWidget {
  const Entree({super.key, required this.child, required this.duree, required this.construire, this.courbe = Curves.easeOutCubic});
  final Widget child;
  final Duration duree;
  final Curve courbe;
  final Widget Function(double t, Widget child) construire;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duree,
      curve: courbe,
      builder: (_, t, enfant) => construire(t, enfant!),
      child: child,
    );
  }
}

/// La glaçure descend du haut de l'écran.
class Verse extends StatelessWidget {
  const Verse({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Entree(
        duree: const Duration(milliseconds: 900),
        construire: (t, c) => FractionalTranslation(translation: Offset(0, -.6 * (1 - t)), child: c),
        child: child,
      );
}

/// L'assiette arrive en roulant depuis la droite.
class Roule extends StatelessWidget {
  const Roule({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Entree(
        duree: const Duration(milliseconds: 800),
        courbe: const Cubic(.2, 1, .25, 1),
        construire: (t, c) => FractionalTranslation(
          translation: Offset(1.2 * (1 - t), 0),
          child: Transform.rotate(angle: (1 - t) * 220 * math.pi / 180, child: c),
        ),
        child: child,
      );
}

/// Un carreau ou une pastille se pose en grandissant.
class Pose extends StatelessWidget {
  const Pose({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Entree(
        duree: const Duration(milliseconds: 420),
        courbe: Curves.easeOutBack,
        construire: (t, c) => Opacity(
          opacity: t.clamp(0, 1),
          child: Transform.scale(scale: .5 + .5 * t, child: c),
        ),
        child: child,
      );
}
