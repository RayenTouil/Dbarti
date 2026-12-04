import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../donnees/depot_donnees.dart';
import '../modeles/profil_nutritionnel.dart';
import '../modeles/recette.dart';
import '../services/service_planning.dart';
import '../theme/typographie.dart';
import 'elements.dart';

/// « 17 recettes sur 22 restent possibles » : change dès qu'on coche une contrainte.
class CompteurRecettes extends StatelessWidget {
  const CompteurRecettes({super.key, required this.profil, this.avecTemps = false});

  /// Copie du profil avec les réponses affichées à l'écran.
  final ProfilNutritionnel profil;

  /// Compte seulement les recettes qui tiennent dans le temps choisi.
  final bool avecTemps;

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Recette>>(
        future: context.read<ServicePlanning>().recettesSures(profil),
        builder: (context, s) {
          final sures = s.data;
          if (sures == null) return const SizedBox(height: 60);
          final total = context.read<DepotDonnees>().recettes.length;
          final n = avecTemps ? sures.where((r) => r.tempsPreparationMin <= profil.tempsMaxMinutes).length : sures.length;
          return Info(
            key: const Key('compteur-recettes'),
            ton: n < 8 ? TonInfo.attention : TonInfo.valide,
            child: Text.rich(TextSpan(children: [
              TextSpan(text: '$n ', style: Textes.titre(26)),
              TextSpan(
                text: avecTemps
                    ? 'recettes en ${profil.tempsMaxMinutes} min ou moins'
                    : 'recettes sur $total restent possibles',
              ),
            ])),
          );
        },
      );
}
