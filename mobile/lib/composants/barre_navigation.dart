import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/couleurs.dart';
import '../theme/typographie.dart';

enum Onglet {
  recettes('Recettes', LucideIcons.soup),
  semaine('Semaine', LucideIcons.layoutGrid),
  courses('Courses', LucideIcons.shoppingBasket),
  frigo('Frigo', LucideIcons.refrigerator),
  profil('Profil', LucideIcons.user);

  const Onglet(this.libelle, this.icone);
  final String libelle;
  final IconData icone;
}

/// Barre flottante en forme de pilule ; l'onglet choisi est vert.
class BarreNavigation extends StatelessWidget {
  const BarreNavigation({super.key, required this.onglet, required this.onChanged});
  final Onglet onglet;
  final ValueChanged<Onglet> onChanged;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: Couleurs.blanc,
            borderRadius: BorderRadius.circular(37),
            boxShadow: const [
              BoxShadow(color: Color(0x552B1B13), blurRadius: 22, offset: Offset(0, 10), spreadRadius: -6),
            ],
          ),
          child: Row(children: [for (final o in Onglet.values) Expanded(child: _bouton(o))]),
        ),
      );

  Widget _bouton(Onglet o) {
    final ici = o == onglet;
    final couleur = ici ? Colors.white : Couleurs.doux;
    return Semantics(
      selected: ici,
      button: true,
      child: Material(
        color: ici ? Couleurs.vert : Colors.transparent,
        borderRadius: BorderRadius.circular(30),
        child: InkWell(
          borderRadius: BorderRadius.circular(30),
          onTap: () => onChanged(o),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              spacing: 2,
              children: [
                Icon(o.icone, size: 22, color: couleur),
                // Le nom rétrécit plutôt que d'être coupé quand le texte est agrandi.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(o.libelle, style: Textes.texte(12.5, fort: true, couleur: couleur)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
