// Écran 07 — Questionnaire 4/6 : Préférences (étape facultative).
// Le pays de cœur fait la base de la semaine ; les cuisines aimées la complètent.
// « Passer » applique les valeurs par défaut : Tunisie à 60 %, toutes les cuisines, 30 minutes au plus.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../composants/assiette.dart';
import '../composants/compteur_recettes.dart';
import '../composants/curseur.dart';
import '../composants/formulaire.dart';
import '../donnees/depot_donnees.dart';
import '../modeles/profil_nutritionnel.dart';
import '../modeles/recette.dart';
import '../theme/couleurs.dart';
import '../theme/typographie.dart';
import 'ecran_questionnaire.dart';

class EtapePreferences extends StatefulWidget {
  const EtapePreferences({super.key, required this.profil});
  final ProfilNutritionnel profil;

  @override
  State<EtapePreferences> createState() => _EtapePreferencesState();
}

class _EtapePreferencesState extends EtatEtape<EtapePreferences> {
  late final Set<String> _cuisines = {...widget.profil.cuisinesPreferees};
  late int _tempsMax = widget.profil.tempsMaxMinutes;
  late String _pays = widget.profil.pays;
  late int _partPays = widget.profil.partPays;

  @override
  Map<String, dynamic> reponses() => {
        'cuisinesPreferees': [for (final c in DepotDonnees.cuisines) if (_cuisines.contains(c)) c],
        'tempsMaxMinutes': _tempsMax,
        'pays': _pays,
        'partPays': _partPays,
      };

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          Text('La cuisine de chez moi', style: Textes.corpsFort),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              spacing: 8,
              children: [
                for (final p in {_pays, ...context.read<DepotDonnees>().pays})
                  Puce(key: Key('pays-$p'), libelle: p, selectionnee: _pays == p, onTap: () => setState(() => _pays = p)),
              ],
            ),
          ),
          Curseur(
            key: const Key('curseur-pays'),
            libelle: 'Sa part dans ma semaine',
            valeur: _partPays,
            min: 0,
            max: 100,
            pas: 10,
            unite: '%',
            onChanged: (v) => setState(() => _partPays = v),
          ),
          Text('Les autres cuisines que j’aime', style: Textes.corpsFort),
          LayoutBuilder(
            builder: (_, c) => Wrap(
              runSpacing: 14,
              children: [
                for (final cuisine in DepotDonnees.cuisines)
                  if (context.read<DepotDonnees>().recettes.where((r) => r.cuisine == cuisine).firstOrNull case final r?)
                    _cuisine(cuisine, r, c.maxWidth / 4),
              ],
            ),
          ),
          Curseur(
            key: const Key('curseur-temps'),
            libelle: 'Temps par repas',
            valeur: _tempsMax,
            min: 15,
            max: 60,
            pas: 5,
            unite: 'min',
            teinte: Teinte.miel,
            onChanged: (v) => setState(() => _tempsMax = v),
          ),
          if (widget.profil.equipements.isNotEmpty)
            CompteurRecettes(
              avecTemps: true,
              profil: widget.profil.copie(context.read<DepotDonnees>())..tempsMaxMinutes = _tempsMax,
            ),
        ],
      );

  Widget _cuisine(String cuisine, Recette recette, double largeur) {
    final choisie = _cuisines.contains(cuisine);
    return Semantics(
      selected: choisie,
      button: true,
      child: InkWell(
        key: Key('cuisine-$cuisine'),
        borderRadius: BorderRadius.circular(24),
        onTap: () => setState(() => choisie ? _cuisines.remove(cuisine) : _cuisines.add(cuisine)),
        child: SizedBox(
          width: largeur,
          child: Column(
            spacing: 6,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Plat(recette: recette, teinte: choisie ? Teinte.vert : Teinte.blanc, taille: largeur - 10),
                  if (choisie) const Positioned(right: -2, bottom: -2, child: Pastille(cochee: true)),
                ],
              ),
              FittedBox(fit: BoxFit.scaleDown, child: Text(cuisine, style: Textes.texte(12.5, fort: true))),
            ],
          ),
        ),
      ),
    );
  }
}
