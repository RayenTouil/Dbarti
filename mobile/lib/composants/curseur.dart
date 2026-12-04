import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/couleurs.dart';
import '../theme/typographie.dart';
import 'boutons.dart';

/// Curseur avec la valeur en grand, et deux boutons pour régler une unité à la fois.
class Curseur extends StatelessWidget {
  const Curseur({
    super.key,
    required this.libelle,
    required this.valeur,
    required this.min,
    required this.max,
    required this.unite,
    required this.onChanged,
    this.teinte = Teinte.vert,
    this.pas = 1,
  });

  final String libelle;
  final int valeur;
  final int min;
  final int max;
  final int pas;
  final String unite;
  final Teinte teinte;
  final ValueChanged<int> onChanged;

  void _regler(int v) => onChanged(v.clamp(min, max));

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 8,
            children: [
              Expanded(child: Text(libelle, style: Textes.corpsFort)),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text('$valeur $unite', style: Textes.titre(26))),
              ),
            ],
          ),
          Row(
            children: [
              _bouton(LucideIcons.minus, '$libelle : moins', valeur > min ? () => _regler(valeur - pas) : null),
              Expanded(
                child: SliderTheme(
                  data: SliderThemeData(
                    trackHeight: 20,
                    activeTrackColor: teinte.couleur,
                    inactiveTrackColor: Couleurs.creux,
                    thumbColor: teinte.couleur,
                    overlayColor: teinte.couleur.withValues(alpha: .12),
                    thumbShape: const _Pouce(),
                    trackShape: const RoundedRectSliderTrackShape(),
                    tickMarkShape: SliderTickMarkShape.noTickMark,
                  ),
                  child: Slider(
                    value: valeur.toDouble().clamp(min.toDouble(), max.toDouble()),
                    min: min.toDouble(),
                    max: max.toDouble(),
                    divisions: (max - min) ~/ pas,
                    semanticFormatterCallback: (v) => '$libelle, ${v.round()} $unite',
                    onChanged: (v) => _regler(v.round()),
                  ),
                ),
              ),
              _bouton(LucideIcons.plus, '$libelle : plus', valeur < max ? () => _regler(valeur + pas) : null),
            ],
          ),
        ],
      );

  Widget _bouton(IconData icone, String nom, VoidCallback? f) =>
      BoutonRond(icone: icone, nom: nom, taille: 48, onPressed: f);
}

/// Pouce rond cerclé de blanc.
class _Pouce extends SliderComponentShape {
  const _Pouce();

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size.square(38);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    context.canvas
      ..drawCircle(
        center + const Offset(0, 3),
        18,
        Paint()
          ..color = const Color(0x552B1B13)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      )
      ..drawCircle(center, 18, Paint()..color = Colors.white)
      ..drawCircle(center, 14, Paint()..color = sliderTheme.thumbColor!);
  }
}
