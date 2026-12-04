// Écran 09 — Questionnaire 6/6 : Équipement (cas inclus « Déclarer son équipement de cuisine »).
// Appareils représentés par des icônes et des noms courants ; état sélectionné marqué par
// une coche et une couleur ; règle d'adaptation expliquée ; le bouton annonce la création du profil.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../composants/compteur_recettes.dart';
import '../composants/formulaire.dart';
import '../composants/icones.dart';
import '../donnees/depot_donnees.dart';
import '../modeles/enumerations.dart';
import '../modeles/profil_nutritionnel.dart';
import '../theme/couleurs.dart';
import '../theme/typographie.dart';
import 'ecran_questionnaire.dart';

class EtapeEquipement extends StatefulWidget {
  const EtapeEquipement({super.key, required this.profil, required this.erreurs});
  final ProfilNutritionnel profil;
  final Map<String, String> erreurs;

  @override
  State<EtapeEquipement> createState() => _EtapeEquipementState();
}

class _EtapeEquipementState extends EtatEtape<EtapeEquipement> {
  late final Set<TypeEquipement> _choisis = {for (final e in widget.profil.equipements) e.type};

  @override
  Map<String, dynamic> reponses() {
    final depot = context.read<DepotDonnees>();
    return {
      'equipements': [for (final t in TypeEquipement.values) if (_choisis.contains(t)) depot.equipement(t)],
    };
  }

  @override
  Widget build(BuildContext context) {
    final depot = context.read<DepotDonnees>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        LayoutBuilder(
          builder: (_, c) => Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [for (final t in TypeEquipement.values) _tuile(t, (c.maxWidth - 20) / 3)],
          ),
        ),
        if (widget.erreurs['equipement'] != null) MessageErreur(widget.erreurs['equipement']!),
        if (_choisis.isNotEmpty)
          CompteurRecettes(
            profil: widget.profil.copie(depot)..equipements = [for (final t in _choisis) depot.equipement(t)],
          ),
        Text('Pas de mixeur ? Nous proposons une autre façon de faire. S’il n’y en a pas, la recette n’est pas proposée.',
            style: Textes.aide),
      ],
    );
  }

  Widget _tuile(TypeEquipement t, double largeur) {
    final on = _choisis.contains(t);
    final texte = on ? Colors.white : Couleurs.brun;
    return Semantics(
      selected: on,
      button: true,
      child: Material(
        color: on ? Couleurs.vert : Couleurs.blanc,
        borderRadius: BorderRadius.circular(30),
        child: InkWell(
          key: Key('equipement-${t.name}'),
          borderRadius: BorderRadius.circular(30),
          onTap: () => setState(() => on ? _choisis.remove(t) : _choisis.add(t)),
          child: Container(
            width: largeur,
            constraints: const BoxConstraints(minHeight: 104),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,
              children: [
                iconeEquipement(t, taille: 30, couleur: texte),
                Text(t.libelle, textAlign: TextAlign.center, style: Textes.texte(13.5, fort: true, couleur: texte, hauteur: 1.2)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
