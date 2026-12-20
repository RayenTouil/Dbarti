// Écran 12 — Les 7 jours : trois carreaux par jour.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../composants/assiette.dart';
import '../composants/ecran_glacure.dart';
import '../modeles/planning_semaine.dart';
import '../modeles/repas.dart';
import '../outils/format.dart';
import '../services/service_authentification.dart';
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
    final profil = context.read<ServiceAuthentification>().utilisateurCourant?.profil;
    return Scaffold(
      body: EcranGlacure(
        teinte: Teinte.vert,
        titre: 'Ma semaine',
        sousTitre: Text(profil == null || profil.partPays == 0
            ? formaterSemaine(p.dateDebut)
            : '${formaterSemaine(p.dateDebut)}\n${p.repasDuPays(profil.pays)} repas sur ${p.repas.length} : ${profil.pays}'),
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
        Align(
          alignment: Alignment.centerLeft,
          child: Wrap(
            spacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                header: true,
                child: Text('${nom[0].toUpperCase()}${nom.substring(1)} ${j.day}', style: Textes.titre(21)),
              ),
              Text('${formaterEntier(p.kcalDuJour(j))} kcal · ${p.nutrimentsDuJour(j).proteines.round()} g prot.', style: Textes.doux),
            ],
          ),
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
        label: '${r.type.libelle} : ${r.titre}',
        excludeSemantics: true,
        child: InkWell(
          key: Key('repas-${r.jour.weekday}-${r.type.name}'),
          borderRadius: BorderRadius.circular(22),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EcranRecette.duRepas(r))),
          child: LayoutBuilder(
            builder: (_, c) => VignettePlat(recette: r.recette, accompagnement: r.accompagnement, largeur: c.maxWidth),
          ),
        ),
      );
}
