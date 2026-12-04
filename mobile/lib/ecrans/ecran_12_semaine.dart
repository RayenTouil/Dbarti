// Écran 12 — Les 7 jours : trois carreaux par jour.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../composants/assiette.dart';
import '../composants/ecran_glacure.dart';
import '../modeles/planning_semaine.dart';
import '../modeles/repas.dart';
import '../outils/format.dart';
import '../services/service_planning.dart';
import '../theme/couleurs.dart';
import '../theme/typographie.dart';
import 'ecran_12_generation.dart';
import 'ecran_14_recette.dart';

class EcranSemaine extends StatelessWidget {
  const EcranSemaine({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ServicePlanning>().planning;
    if (p == null) return const Scaffold();
    return Scaffold(
      body: EcranGlacure(
        teinte: Teinte.vert,
        titre: 'Ma semaine',
        sousTitre: Text(formaterSemaine(p.dateDebut)),
        retour: true,
        finEntete: Align(
          alignment: Alignment.centerRight,
          child: IconButton(
            tooltip: 'Refaire la semaine',
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: .24),
              foregroundColor: Colors.white,
              fixedSize: const Size.square(48),
            ),
            onPressed: () =>
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EcranGeneration())),
            icon: const Icon(LucideIcons.refreshCw, size: 21),
          ),
        ),
        children: [for (final j in p.jours) _jour(context, p, j)],
      ),
    );
  }

  Widget _jour(BuildContext context, PlanningSemaine p, DateTime j) {
    final nom = joursLongs[j.weekday - 1];
    return Column(
      spacing: 6,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text('${nom[0].toUpperCase()}${nom.substring(1)} ${j.day}', style: Textes.titre(21)),
              ),
            ),
            Text('${formaterEntier(p.kcalDuJour(j))} kcal', style: Textes.doux),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [for (final r in p.repasDuJour(j)) Expanded(child: _repas(context, r))],
        ),
      ],
    );
  }

  Widget _repas(BuildContext context, Repas r) => Semantics(
        button: true,
        label: '${r.type.libelle} : ${r.recette.titre}',
        excludeSemantics: true,
        child: InkWell(
          key: Key('repas-${r.jour.weekday}-${r.type.name}'),
          borderRadius: BorderRadius.circular(22),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EcranRecette.duRepas(r))),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 5,
            children: [
              Carreau(recette: r.recette, teinte: Teinte.tour(r.type.index), hauteur: 92),
              Text(r.recette.titre.split(RegExp(', | et ')).first, style: Textes.texte(13, fort: true, hauteur: 1.2)),
            ],
          ),
        ),
      );
}
