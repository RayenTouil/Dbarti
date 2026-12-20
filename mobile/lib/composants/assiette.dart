import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../modeles/ingredient.dart';
import '../modeles/recette.dart';
import '../theme/couleurs.dart';
import '../theme/typographie.dart';

/// Photos rondes prises d'au-dessus ; les autres plats sont détourés.
const _photosRondes = {'curry', 'chili', 'ojja', 'pizza', 'sautee', 'poisson'};

/// Image d'un fichier de l'application, ou d'un lien (photo Wikimedia, produit Carrefour).
ImageProvider imageDe(String chemin) => chemin.startsWith('http') ? NetworkImage(chemin) : AssetImage(chemin);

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
    final url = recette.photoUrl;
    final base = url.replaceFirst('_t.webp', '');
    final enLigne = url.startsWith('http');
    final ingredients = recette.sansPhotoDuPlat ? _ingredients() : const <String>[];
    final ronde = enLigne || _photosRondes.contains(base.split('/').last);
    return Semantics(
      image: true,
      label: recette.titre,
      excludeSemantics: true,
      child: Assiette(teinte: teinte, taille: taille, child: switch (ingredients.length) {
        >= 2 => _composition(ingredients),
        _ when url.isEmpty => null,
        _ => ronde ? _ronde(enLigne ? url : '${base}_r.webp') : _detouree(base),
      }),
    );
  }

  /// Photos des ingrédients les plus présents, un par rayon d'abord.
  List<String> _ingredients() {
    final lignes = [for (final l in recette.lignes) if (l.ingredient.photoUrl?.isNotEmpty ?? false) l]
      ..sort((a, b) => b.ingredient.grammes(b.quantite, b.unite).compareTo(a.ingredient.grammes(a.quantite, a.unite)));
    return {for (final l in lignes) l.ingredient.photoUrl!}.take(4).toList();
  }

  /// Sans photo du plat : ses ingrédients dressés dans l'assiette, plutôt qu'une photo qui montre autre chose.
  Widget _composition(List<String> photos) {
    final rond = taille * (photos.length == 2 ? .40 : .36);
    return SizedBox.square(
      dimension: taille * .74,
      child: Stack(
        children: [
          for (final (i, photo) in photos.indexed)
            Align(
              alignment: Alignment(
                math.cos(math.pi * (2 * i / photos.length - .75)) * (photos.length == 2 ? .9 : 1),
                math.sin(math.pi * (2 * i / photos.length - .75)) * (photos.length == 2 ? .9 : 1),
              ),
              child: _pastille(photo, rond),
            ),
        ],
      ),
    );
  }

  Widget _ronde(String image) => _pastille(image, taille * .68);

  Widget _pastille(String image, double cote) => Container(
        width: cote,
        height: cote,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white54, width: taille * .012),
          boxShadow: [BoxShadow(color: const Color(0x66140A05), blurRadius: taille * .05, offset: Offset(0, taille * .03))],
          image: DecorationImage(image: imageDe(image), fit: BoxFit.cover, onError: (_, _) {}),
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

/// Vignette d'un plat, la même dans toutes les listes : le plat dans une assiette émaillée
/// blanche, son nom dessous, et l'accompagnement dans une petite assiette posée contre elle.
class VignettePlat extends StatelessWidget {
  const VignettePlat({
    super.key,
    required this.recette,
    required this.largeur,
    this.accompagnement,
    this.details,
    this.marque,
  });

  final Recette recette;
  final Recette? accompagnement;
  final double largeur;

  /// Ligne discrète sous le nom (« 25 min · Tunisienne »).
  final String? details;

  /// Petite étiquette posée sur l'assiette (« remplacé »).
  final Widget? marque;

  @override
  Widget build(BuildContext context) {
    final a = accompagnement;
    final assiette = largeur * .9;
    return Column(
      spacing: 6,
      children: [
        SizedBox(
          width: largeur,
          height: assiette,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Align(alignment: Alignment.topCenter, child: Plat(recette: recette, teinte: Teinte.blanc, taille: assiette)),
              if (a != null)
                Positioned(
                  right: 0,
                  bottom: -largeur * .04,
                  child: Plat(recette: a, teinte: Teinte.blanc, taille: largeur * .42),
                ),
              if (marque case final m?) Positioned(left: 0, bottom: 0, child: m),
            ],
          ),
        ),
        Text(
          recette.titre,
          textAlign: TextAlign.center,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: Textes.texte(largeur < 120 ? 13 : 15, fort: true, hauteur: 1.2),
        ),
        if (a != null)
          Text(
            '+ ${a.titre}',
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Textes.texte(largeur < 120 ? 12 : 13.5, couleur: Couleurs.doux, hauteur: 1.2),
          ),
        if (details case final d?) Text(d, textAlign: TextAlign.center, style: Textes.aide),
      ],
    );
  }
}

/// La photo d'un ingrédient, en petit carré arrondi ; rien s'il n'en a pas.
class PhotoIngredient extends StatelessWidget {
  const PhotoIngredient(this.ingredient, {super.key, required this.taille});
  final Ingredient ingredient;
  final double taille;

  @override
  Widget build(BuildContext context) => switch (ingredient.photoUrl) {
        final url? when url.isNotEmpty => ClipRRect(
            borderRadius: BorderRadius.circular(taille / 3),
            child: Image(
              image: imageDe(url),
              width: taille,
              height: taille,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => SizedBox.square(dimension: taille),
            ),
          ),
        _ => const SizedBox.shrink(),
      };
}
