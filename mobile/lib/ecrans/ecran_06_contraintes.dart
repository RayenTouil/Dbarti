// Écran 06 — Questionnaire 3/6 : Contraintes.
// Allergies en puces (un appui, aucune saisie), régime, aliments refusés retirables (×).
// Règle annoncée : une recette qui contient un aliment exclu n'est jamais proposée.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../composants/compteur_recettes.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../donnees/depot_donnees.dart';
import '../modeles/enumerations.dart';
import '../modeles/ingredient.dart';
import '../modeles/profil_nutritionnel.dart';
import '../theme/couleurs.dart';
import '../theme/theme.dart';
import '../theme/typographie.dart';
import 'ecran_questionnaire.dart';

class EtapeContraintes extends StatefulWidget {
  const EtapeContraintes({super.key, required this.profil});
  final ProfilNutritionnel profil;

  @override
  State<EtapeContraintes> createState() => _EtapeContraintesState();
}

class _EtapeContraintesState extends EtatEtape<EtapeContraintes> {
  late final Set<Allergene> _allergies = {...widget.profil.allergies};
  late Regime _regime = widget.profil.regime;
  late final List<Ingredient> _exclus = [...widget.profil.exclus];

  @override
  Map<String, dynamic> reponses() => {
        'allergies': [for (final a in Allergene.values) if (_allergies.contains(a)) a],
        'regime': _regime,
        'exclus': List<Ingredient>.of(_exclus),
      };

  Future<void> _ajouterAliment() async {
    final depot = context.read<DepotDonnees>();
    final choix = await showModalBottomSheet<Ingredient>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ChoixAliment(
        ingredients: [for (final i in depot.ingredientsTries) if (!_exclus.contains(i)) i],
      ),
    );
    if (choix != null) setState(() => _exclus.add(choix));
  }

  ProfilNutritionnel get _essai => widget.profil.copie(context.read<DepotDonnees>())
    ..allergies = _allergies.toList()
    ..regime = _regime
    ..exclus = _exclus;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          if (widget.profil.equipements.isNotEmpty) CompteurRecettes(profil: _essai),
          Text('Allergies et intolérances', style: Textes.corpsFort),
          _puces([
            for (final a in Allergene.values)
              Puce(
                key: Key('allergie-${a.name}'),
                libelle: a.libelle,
                teinte: Teinte.piment,
                selectionnee: _allergies.contains(a),
                onTap: () => setState(() => _allergies.contains(a) ? _allergies.remove(a) : _allergies.add(a)),
              ),
          ]),
          Text('Aliments qu’on ne mange pas', style: Textes.corpsFort),
          _puces([
            for (final i in _exclus)
              Puce(
                key: Key('exclu-${i.id}'),
                libelle: i.nom,
                teinte: Teinte.piment,
                selectionnee: true,
                onTap: () => setState(() => _exclus.remove(i)),
              ),
            Puce(
              key: const Key('ajouter-aliment'),
              libelle: 'Ajouter un aliment',
              selectionnee: false,
              onTap: _ajouterAliment,
            ),
          ]),
          Text('Régime', style: Textes.corpsFort),
          _puces([
            for (final r in Regime.values)
              Puce(
                key: Key('regime-${r.name}'),
                libelle: r.libelle,
                selectionnee: _regime == r,
                onTap: () => setState(() => _regime = r),
              ),
          ]),
          const Info(
            icone: LucideIcons.shieldCheck,
            child: Text('Une recette qui contient un de ces aliments ne sera jamais proposée.'),
          ),
        ],
      );

  Widget _puces(List<Widget> puces) => Wrap(spacing: 8, runSpacing: 8, children: puces);
}

/// Feuille du bas pour choisir un aliment à exclure, avec une recherche.
class _ChoixAliment extends StatefulWidget {
  const _ChoixAliment({required this.ingredients});
  final List<Ingredient> ingredients;

  @override
  State<_ChoixAliment> createState() => _ChoixAlimentState();
}

class _ChoixAlimentState extends State<_ChoixAliment> {
  String _filtre = '';

  @override
  Widget build(BuildContext context) {
    final visibles = widget.ingredients
        .where((i) => i.nom.toLowerCase().contains(_filtre.toLowerCase()))
        .toList();
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.7,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Espaces.marge),
            child: TextField(
              autofocus: true,
              onChanged: (v) => setState(() => _filtre = v),
              decoration: InputDecoration(
                hintText: 'Chercher un aliment',
                prefixIcon: const Icon(LucideIcons.search, size: 18),
                filled: true,
                fillColor: Couleurs.blanc,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              itemCount: visibles.length,
              itemBuilder: (_, i) => ListTile(
                key: Key('aliment-${visibles[i].id}'),
                minTileHeight: 48,
                title: Text(visibles[i].nom, style: Textes.corps),
                onTap: () => Navigator.of(context).pop(visibles[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
