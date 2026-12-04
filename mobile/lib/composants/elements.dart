import 'package:flutter/material.dart' hide Adaptation;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../modeles/adaptation.dart';
import '../modeles/enumerations.dart';
import '../theme/couleurs.dart';
import '../theme/theme.dart';
import '../theme/typographie.dart';

/// Bloc blanc arrondi.
class Bloc extends StatelessWidget {
  const Bloc({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.onTap});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), boxShadow: ombreBloc),
        child: Material(
          color: Couleurs.blanc,
          borderRadius: BorderRadius.circular(28),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(width: double.infinity, child: Padding(padding: padding, child: child)),
          ),
        ),
      );
}

enum TonInfo { valide, attention, erreur }

/// Information : vert = c'est bon, miel = attention, rouge = erreur. Toujours avec une icône.
class Info extends StatelessWidget {
  const Info({super.key, required this.child, this.ton = TonInfo.valide, this.icone, this.action});
  final Widget child;
  final TonInfo ton;
  final IconData? icone;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final (fond, texte, parDefaut) = switch (ton) {
      TonInfo.valide => (Couleurs.vertClair, Couleurs.vertFonce, LucideIcons.circleCheck),
      TonInfo.attention => (Couleurs.mielClair, Couleurs.mielTexte, LucideIcons.triangleAlert),
      TonInfo.erreur => (Couleurs.erreurClair, Couleurs.erreur, LucideIcons.circleAlert),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icone ?? parDefaut, size: 19, color: texte)),
              Expanded(child: DefaultTextStyle(style: Textes.texte(14.5, couleur: texte), child: child)),
            ],
          ),
          ?action,
        ],
      ),
    );
  }
}

/// Jauge ronde : ce qui est dépensé sur le budget.
class Jauge extends StatelessWidget {
  const Jauge({super.key, required this.part, required this.teinte, this.fond = Couleurs.creux});
  final double part;
  final Teinte teinte;
  final Color fond;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 22,
          child: ColoredBox(
            color: fond,
            child: Align(
              alignment: Alignment.centerLeft,
              child: AnimatedFractionallySizedBox(
                duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 600),
                curve: Curves.easeOutCubic,
                widthFactor: part.clamp(0, 1),
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color.lerp(teinte.couleur, Colors.white, .4)!, teinte.couleur, teinte.ombre],
                      stops: const [0, .5, 1],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Bocal rempli selon une part (protéines, glucides, lipides).
class Bocal extends StatelessWidget {
  const Bocal({super.key, required this.part, required this.teinte});
  final double part;
  final Teinte teinte;

  static const _forme = BorderRadius.vertical(top: Radius.circular(22), bottom: Radius.circular(38));

  @override
  Widget build(BuildContext context) => Container(
        width: 84,
        height: 108,
        clipBehavior: Clip.antiAlias,
        decoration: const BoxDecoration(color: Couleurs.blanc, borderRadius: _forme),
        foregroundDecoration: BoxDecoration(
          borderRadius: _forme,
          border: Border.all(color: Color.lerp(teinte.couleur, Colors.white, .5)!, width: 4),
        ),
        alignment: Alignment.bottomCenter,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            FractionallySizedBox(
              heightFactor: part.clamp(0, 1),
              widthFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color.lerp(teinte.couleur, Colors.white, .25)!, teinte.couleur, teinte.ombre],
                    stops: const [0, .4, 1],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 13,
              top: 12,
              child: Container(
                width: 10,
                height: 62,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  color: Colors.white.withValues(alpha: .55),
                ),
              ),
            ),
          ],
        ),
      );
}

/// Barre d'avancement en pastilles (questionnaire, mode cuisine).
class Pas extends StatelessWidget {
  const Pas({super.key, required this.etape, required this.total, required this.sur});
  final int etape;
  final int total;
  final Teinte sur;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Étape $etape sur $total',
        child: Row(
          spacing: 6,
          children: [
            for (var i = 1; i <= total; i++)
              Expanded(
                child: Container(
                  height: 12,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    color: i > etape
                        ? Colors.white.withValues(alpha: .3)
                        : (sur == Teinte.miel ? Couleurs.brun : Couleurs.miel),
                  ),
                ),
              ),
          ],
        ),
      );
}

/// « Sans mixeur : les tomates… » → « Sans mixeur ».
String titreAdaptation(Adaptation a) {
  if (a.type == TypeAdaptation.ingredientLocal) return 'Ingrédient local';
  final i = a.description.indexOf(' :');
  return i < 0 ? a.description : a.description.substring(0, i);
}

/// Ligne de résumé : ce que c'est à gauche, la valeur à droite.
class LigneReglage extends StatelessWidget {
  const LigneReglage({super.key, required this.titre, required this.valeur, this.onTap, this.derniere = false});
  final String titre;
  final String valeur;
  final VoidCallback? onTap;
  final bool derniere;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(border: derniere ? null : const Border(bottom: BorderSide(color: Couleurs.trait))),
          child: Row(
            spacing: 14,
            children: [
              ConstrainedBox(constraints: const BoxConstraints(maxWidth: 124), child: Text(titre, style: Textes.doux)),
              Expanded(child: Text(valeur, textAlign: TextAlign.right, style: Textes.corpsFort)),
              if (onTap != null) const Icon(LucideIcons.chevronRight, size: 18, color: Couleurs.doux),
            ],
          ),
        ),
      );
}
