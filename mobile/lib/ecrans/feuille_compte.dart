// Feuille « compte demandé » : montrée au visiteur qui touche une fonction réservée.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../composants/assiette.dart';
import '../composants/boutons.dart';
import '../donnees/depot_donnees.dart';
import '../theme/couleurs.dart';
import '../theme/theme.dart';
import '../theme/typographie.dart';
import 'ecran_02_inscription.dart';

Future<void> demanderCompte(BuildContext context) async {
  final depot = context.read<DepotDonnees>();
  final creer = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (c) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(Espaces.marge, 0, Espaces.marge, 20),
      child: SafeArea(top: false, child: _contenu(c, depot)),
    ),
  );
  if (creer != true || !context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranInscription()));
}

Widget _contenu(BuildContext c, DepotDonnees depot) => Column(
      spacing: 10,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            children: [
              Plat(recette: depot.recette('r-porridge'), teinte: Teinte.miel, taille: 92),
              Plat(recette: depot.recette('r-curry'), teinte: Teinte.vert, taille: 124),
              Plat(recette: depot.recette('r-penne-thon'), teinte: Teinte.cobalt, taille: 92),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text('Votre semaine vous attend', textAlign: TextAlign.center, style: Textes.titre(28)),
        Text(
          'La semaine, les courses et le profil demandent un compte.',
          textAlign: TextAlign.center,
          style: Textes.texte(16, couleur: Couleurs.doux),
        ),
        Bouton(libelle: 'Créer un compte', onPressed: () => Navigator.of(c).pop(true)),
        Lien(libelle: 'Plus tard', onPressed: () => Navigator.of(c).pop(false)),
      ],
    );
