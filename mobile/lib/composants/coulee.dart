import 'package:flutter/material.dart';

import '../theme/couleurs.dart';
import 'mouvement.dart';

/// En-tête « Glaçure » : une couleur qui coule en gouttes rondes, avec le contenu posé dessus.
/// La hauteur suit le contenu : un texte agrandi ne déborde pas.
class Coulee extends StatelessWidget {
  const Coulee({
    super.key,
    required this.teinte,
    required this.child,
    this.gouttes = const [26, 64, 34, 12, 48, 20],
    this.depasse = 0,
  });

  final Teinte teinte;
  final Widget child;
  final List<double> gouttes;

  /// Partie basse du contenu qui dépasse de la couleur (grande assiette à cheval sur le bord).
  final double depasse;

  static const _hauteurGouttes = 78.0;

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          Positioned.fill(
            child: Verse(
              child: CustomPaint(painter: _PeintreCoulee(teinte, gouttes, depasse > 0 ? depasse : _hauteurGouttes)),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(padding: EdgeInsets.only(bottom: depasse > 0 ? 0 : _hauteurGouttes), child: child),
          ),
        ],
      );
}

class _PeintreCoulee extends CustomPainter {
  _PeintreCoulee(this.teinte, this.gouttes, this.sous);
  final Teinte teinte;
  final List<double> gouttes;
  final double sous;

  Path _chemin(Size s, double h) {
    final w = s.width / gouttes.length;
    final p = Path()
      ..moveTo(0, -s.height)
      ..lineTo(s.width, -s.height)
      ..lineTo(s.width, h);
    var x = s.width;
    for (final longueur in gouttes.reversed) {
      final fin = x - w, r = w * .3;
      final bout = h + (longueur < r + 16 ? r + 16 : longueur);
      p
        ..cubicTo(x - w * .12, h + 2, x - w * .2, h + 4, x - w * .2, h + 12)
        ..lineTo(x - w * .2, bout - r)
        ..arcToPoint(Offset(fin + w * .2, bout - r), radius: Radius.circular(r))
        ..lineTo(fin + w * .2, h + 12)
        ..cubicTo(fin + w * .2, h + 4, fin + w * .12, h + 2, fin, h);
      x = fin;
    }
    return p..close();
  }

  @override
  void paint(Canvas canvas, Size s) {
    final h = s.height - sous;
    final chemin = _chemin(s, h);
    canvas
      ..drawPath(
        chemin.shift(const Offset(0, 8)),
        Paint()
          ..color = Couleurs.brun.withValues(alpha: .2)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      )
      ..drawPath(
        chemin,
        Paint()
          ..shader = LinearGradient(
            begin: const Alignment(-.12, -1),
            end: const Alignment(.12, 1),
            colors: [teinte.couleur, teinte.couleur, teinte.ombre],
            stops: const [0, .6, 1],
          ).createShader(Rect.fromLTWH(0, 0, s.width, h + 90)),
      );
    _reflets(canvas, s, h);
  }

  void _reflets(Canvas canvas, Size s, double h) {
    final w = s.width / gouttes.length;
    final reflet = Paint()
      ..color = Colors.white.withValues(alpha: .42)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < gouttes.length; i++) {
      if (gouttes[i] <= 30) continue;
      final x = i * w + w * .38;
      canvas.drawLine(Offset(x, h + 14), Offset(x, h + 14 + gouttes[i] * .36), reflet);
    }
  }

  @override
  bool shouldRepaint(_PeintreCoulee old) => old.teinte != teinte || old.sous != sous;
}
