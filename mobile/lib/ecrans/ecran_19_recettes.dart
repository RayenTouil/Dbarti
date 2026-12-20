// Écran 19 — Toutes les recettes : recherche, cuisines, et filtre « Sûres pour nous ».
// Un visiteur peut chercher et lire, sans rien enregistrer.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../composants/assiette.dart';
import '../composants/boutons.dart';
import '../composants/ecran_glacure.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../donnees/depot_donnees.dart';
import '../modeles/recette.dart';
import '../outils/horloge.dart';
import '../outils/recherche.dart';
import '../services/service_authentification.dart';
import '../services/service_planning.dart';
import '../theme/couleurs.dart';
import '../theme/theme.dart';
import '../theme/typographie.dart';
import 'ecran_14_recette.dart';

class EcranRecettes extends StatefulWidget {
  const EcranRecettes({super.key, this.visiteur = false});
  final bool visiteur;

  @override
  State<EcranRecettes> createState() => _EcranRecettesState();
}

class _EcranRecettesState extends State<EcranRecettes> {
  final _texte = TextEditingController();
  String? _cuisine;
  bool _nouvelles = false;
  late bool _seulementSures = !widget.visiteur;
  Set<Recette>? _sures;

  /// Plus de 500 recettes : on en montre 40, puis 40 de plus à chaque appui.
  int _nombre = 40;

  @override
  void initState() {
    super.initState();
    _chargerSures();
  }

  @override
  void dispose() {
    _texte.dispose();
    super.dispose();
  }

  Future<void> _chargerSures() async {
    final p = context.read<ServiceAuthentification>().utilisateurCourant?.profil;
    if (widget.visiteur || p == null) return;
    final sures = await context.read<ServicePlanning>().recettesSures(p);
    if (mounted) setState(() => _sures = sures.toSet());
  }

  List<Recette> get _visibles {
    final jour = maintenant();
    return [
      for (final r in chercherRecettes(context.read<DepotDonnees>().recettes, texte: _texte.text, cuisine: _cuisine))
        if ((!_seulementSures || (_sures?.contains(r) ?? false)) && (!_nouvelles || r.estNouvelle(jour))) r,
    ];
  }

  @override
  Widget build(BuildContext context) => EcranGlacure(
        teinte: widget.visiteur ? Teinte.vert : Teinte.miel,
        titre: 'Recettes',
        tailleTitre: 40,
        sousTitre: widget.visiteur ? const Text('Vous visitez sans compte. Rien n’est enregistré.') : null,
        basLibre: Espaces.sousNavigation,
        children: [
          _recherche(),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(spacing: 8, children: _filtres()),
          ),
          _grille(),
        ],
      );

  Widget _recherche() => TextField(
        key: const Key('chercher-recette'),
        controller: _texte,
        onChanged: (_) => setState(() => _nombre = 40),
        textInputAction: TextInputAction.search,
        style: Textes.texte(16),
        decoration: InputDecoration(
          hintText: 'Pois chiches, riz, penne…',
          hintStyle: Textes.texte(16, couleur: Couleurs.doux),
          prefixIcon: const Icon(LucideIcons.search, size: 22, color: Couleurs.brun),
          filled: true,
          fillColor: Couleurs.blanc,
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 17),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none),
        ),
      );

  List<Widget> _filtres() => [
        if (!widget.visiteur)
          Puce(
            key: const Key('filtre-sures'),
            libelle: 'Sûres pour nous',
            selectionnee: _seulementSures,
            onTap: () => setState(() {
              _seulementSures = !_seulementSures;
              _nombre = 40;
            }),
          ),
        if (context.read<DepotDonnees>().recettes.any((r) => r.estNouvelle(maintenant())))
          Puce(
            key: const Key('filtre-nouvelles'),
            libelle: 'Nouvelles',
            selectionnee: _nouvelles,
            onTap: () => setState(() {
              _nouvelles = !_nouvelles;
              _nombre = 40;
            }),
          ),
        for (final c in DepotDonnees.cuisines)
          Puce(
            key: Key('filtre-$c'),
            libelle: c,
            selectionnee: _cuisine == c,
            onTap: () => setState(() {
              _cuisine = _cuisine == c ? null : c;
              _nombre = 40;
            }),
          ),
      ];

  Widget _grille() {
    if (_seulementSures && _sures == null) return const Center(child: CircularProgressIndicator());
    final l = _visibles;
    if (l.isEmpty) {
      return Bloc(
        child: Column(
          children: [
            Text('Aucune recette', style: Textes.titre(22)),
            Text('Essayez un autre mot ou une autre cuisine.', textAlign: TextAlign.center, style: Textes.doux),
          ],
        ),
      );
    }
    final montrees = l.take(_nombre).toList();
    return Column(
      spacing: 16,
      children: [
        Text('${l.length} recette${l.length > 1 ? 's' : ''}', key: const Key('nombre-recettes'), style: Textes.aide),
        LayoutBuilder(
          builder: (_, c) => Wrap(
            spacing: 14,
            runSpacing: 18,
            children: [
              for (var i = 0; i < montrees.length; i++)
                SizedBox(width: (c.maxWidth - 14) / 2, child: _tuile(montrees[i], (c.maxWidth - 14) / 2)),
            ],
          ),
        ),
        if (l.length > montrees.length)
          Bouton(
            key: const Key('voir-plus'),
            libelle: 'Voir plus de recettes',
            teinte: Teinte.blanc,
            onPressed: () => setState(() => _nombre += 40),
          ),
      ],
    );
  }

  Widget _tuile(Recette r, double largeur) => InkWell(
        key: Key('recette-${r.id}'),
        borderRadius: BorderRadius.circular(22),
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => EcranRecette(recette: r, visiteur: widget.visiteur))),
        child: VignettePlat(recette: r, largeur: largeur, details: '${r.tempsPreparationMin} min · ${r.cuisine}'),
      );
}
