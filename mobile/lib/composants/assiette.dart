import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../modeles/recette.dart';
import '../theme/couleurs.dart';

/// Photos rondes prises d'au-dessus ; les autres plats sont détourés.
const _photosRondes = {'curry', 'chili', 'ojja', 'pizza', 'sautee', 'poisson'};

/// Assiette en céramique glacée, vide ou garnie.
class Assiette extends StatelessWidget {
  const Assiette({super.key, required this.teinte, required this.taille, this.child});
  final Teinte teinte;
  final double taille;
  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _PeintreAssiette(teinte),
        child: SizedBox.square(dimension: taille, child: Center(child: child)),
      );
}

/// Le plat d'une recette, posé dans son assiette.
class Plat extends StatelessWidget {
  const Plat({super.key, required this.recette, required this.teinte, required this.taille});
  final Recette recette;
  final Teinte teinte;
  final double taille;

  @override
  Widget build(BuildContext context) {
    final base = recette.photoUrl.replaceFirst('_t.webp', '');
    final ronde = _photosRondes.contains(base.split('/').last);
    return Semantics(
      image: true,
      label: recette.titre,
      excludeSemantics: true,
      child: Assiette(teinte: teinte, taille: taille, child: ronde ? _ronde(base) : _detouree(base)),
    );
  }

  Widget _ronde(String base) => Container(
        width: taille * .68,
        height: taille * .68,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white54, width: taille * .012),
          boxShadow: [BoxShadow(color: const Color(0x66140A05), blurRadius: taille * .05, offset: Offset(0, taille * .03))],
          image: DecorationImage(image: AssetImage('${base}_r.webp'), fit: BoxFit.cover),
        ),
      );

  Widget _detouree(String base) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: taille * .84, maxHeight: taille * .8),
        child: Image.asset('${base}_c.webp', width: taille * .84, fit: BoxFit.contain),
      );
}

class _PeintreAssiette extends CustomPainter {
  _PeintreAssiette(this.teinte);
  final Teinte teinte;

  @override
  void paint(Canvas canvas, Size s) {
    final r = s.width / 2, c = Offset(r, r), t = teinte;
    canvas
      ..drawCircle(
        c + Offset(0, r * .17),
        r * .94,
        Paint()
          ..color = const Color(0x802B1B13)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .11),
      )
      ..drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Color.lerp(t.couleur, t.ombre, .22)!,
              Color.lerp(t.couleur, t.ombre, .22)!,
              Color.lerp(t.couleur, Colors.white, .1)!,
              t.couleur,
              Color.lerp(t.couleur, t.ombre, .4)!,
              t.ombre,
            ],
            stops: const [0, .5, .58, .76, .94, 1],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    _filet(canvas, c, r);
    _reflet(canvas, c, r);
  }

  /// Petits traits peints à la main sur le bord.
  void _filet(Canvas canvas, Offset c, double r) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: .72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .065;
    final rect = Rect.fromCircle(center: c, radius: r * .865);
    for (var i = 0; i < 24; i++) {
      canvas.drawArc(rect, i * math.pi / 12, math.pi / 36, false, p);
    }
  }

  void _reflet(Canvas canvas, Offset c, double r) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = r * .055;
    final rect = Rect.fromCircle(center: c, radius: r * .77);
    canvas
      ..drawArc(rect, -2.75, .75, false, p..color = Colors.white.withValues(alpha: .85))
      ..drawArc(rect, .5, .4, false, p..color = Colors.white.withValues(alpha: .3));
  }

  @override
  bool shouldRepaint(_PeintreAssiette old) => old.teinte != teinte;
}

/// Carreau vernis avec la photo du plat.
class Carreau extends StatelessWidget {
  const Carreau({super.key, required this.recette, required this.teinte, required this.hauteur});
  final Recette recette;
  final Teinte teinte;
  final double hauteur;

  @override
  Widget build(BuildContext context) => Container(
        height: hauteur,
        width: double.infinity,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color.lerp(teinte.couleur, Colors.white, .3)!, teinte.couleur, teinte.ombre],
            stops: const [0, .4, 1],
          ),
          boxShadow: const [BoxShadow(color: Color(0x662B1B13), blurRadius: 10, offset: Offset(0, 7), spreadRadius: -5)],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(recette.photoUrl, fit: BoxFit.cover, semanticLabel: recette.titre),
              Align(
                alignment: Alignment.topCenter,
                child: FractionallySizedBox(
                  heightFactor: .34,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.white.withValues(alpha: .45), Colors.white.withValues(alpha: 0)],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}
