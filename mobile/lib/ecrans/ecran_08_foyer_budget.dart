// Écran 08 — Questionnaire 5/6 : Foyer et budget.
// Personnes réglées avec − et + (pas de clavier), budget en dinars traduit en coût par jour,
// enseigne qui détermine le catalogue et les prix de la liste de courses.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../composants/assiette.dart';
import '../composants/boutons.dart';
import '../composants/elements.dart';
import '../composants/curseur.dart';
import '../composants/formulaire.dart';
import '../donnees/depot_donnees.dart';
import '../modeles/enseigne.dart';
import '../modeles/profil_nutritionnel.dart';
import '../outils/format.dart';
import '../theme/couleurs.dart';
import '../theme/typographie.dart';
import 'ecran_questionnaire.dart';

class EtapeFoyerBudget extends StatefulWidget {
  const EtapeFoyerBudget({super.key, required this.profil, required this.erreurs});
  final ProfilNutritionnel profil;
  final Map<String, String> erreurs;

  @override
  State<EtapeFoyerBudget> createState() => _EtapeFoyerBudgetState();
}

class _EtapeFoyerBudgetState extends EtatEtape<EtapeFoyerBudget> {
  late int _personnes = widget.profil.nbPersonnes;
  late int _budget = (widget.profil.budgetHebdoDT ?? 100).round();
  late Enseigne? _enseigne = widget.profil.enseigne;

  @override
  Map<String, dynamic> reponses() =>
      {'nbPersonnes': _personnes, 'budgetHebdoDT': _budget.toDouble(), 'enseigne': _enseigne};

  @override
  Widget build(BuildContext context) {
    final e = widget.erreurs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        _table(),
        Curseur(
          key: const Key('curseur-budget'),
          libelle: 'Budget de la semaine',
          valeur: _budget,
          min: 10,
          max: _budget > 500 ? 1000 : 500,
          pas: 5,
          unite: 'DT',
          teinte: Teinte.miel,
          onChanged: (v) => setState(() => _budget = v),
        ),
        Text('Soit environ ${formaterDT(_budget / 7)} par jour.', style: Textes.aide),
        if (e['budget'] != null) MessageErreur(e['budget']!),
        Text('Magasin', style: Textes.corpsFort),
        for (final m in context.read<DepotDonnees>().enseignes)
          Option(
            key: Key('enseigne-${m.id}'),
            titre: m.nom,
            detail: m.description,
            selectionnee: _enseigne == m,
            onTap: () => setState(() => _enseigne = m),
            fin: Pastille(cochee: _enseigne == m),
          ),
        if (e['enseigne'] != null) MessageErreur(e['enseigne']!),
      ],
    );
  }

  /// Une assiette par personne autour de la table.
  Widget _table() {
    final depot = context.read<DepotDonnees>();
    const plats = ['r-curry', 'r-grecque', 'r-ojja', 'r-porridge'];
    return Bloc(
      child: Column(
        spacing: 12,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              BoutonRond(
                icone: LucideIcons.minus,
                nom: 'Une personne de moins',
                teinte: Teinte.blanc,
                onPressed: _personnes > 1 ? () => setState(() => _personnes--) : null,
              ),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(children: [
                    Text('$_personnes', style: Textes.titre(46)),
                    Text(_personnes > 1 ? 'personnes' : 'personne', style: Textes.doux),
                  ]),
                ),
              ),
              BoutonRond(
                icone: LucideIcons.plus,
                nom: 'Une personne de plus',
                teinte: Teinte.miel,
                onPressed: _personnes < 10 ? () => setState(() => _personnes++) : null,
              ),
            ],
          ),
          ExcludeSemantics(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 4,
              runSpacing: 4,
              children: [
                for (var i = 0; i < _personnes; i++)
                  Plat(recette: depot.recette(plats[i % 4]), teinte: Teinte.tour(i), taille: 50),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
