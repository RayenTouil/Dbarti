// Écran 14 — Recette : le plat, ce qui change pour votre cuisine, ingrédients et étapes.
// Ouverte depuis la semaine, la liste des recettes, ou sans compte. Une recette interdite
// pour la famille l'annonce en rouge et ne se cuisine pas.
import 'package:flutter/material.dart' hide Adaptation;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../composants/assiette.dart';
import '../composants/boutons.dart';
import '../composants/coulee.dart';
import '../composants/elements.dart';
import '../composants/formulaire.dart';
import '../composants/mouvement.dart';
import '../donnees/depot_donnees.dart';
import '../modeles/adaptation.dart';
import '../modeles/recette.dart';
import '../modeles/repas.dart';
import '../outils/format.dart';
import '../services/service_authentification.dart';
import '../services/service_planning.dart';
import '../theme/couleurs.dart';
import '../theme/theme.dart';
import '../theme/typographie.dart';
import 'ecran_02_inscription.dart';
import 'ecran_15_mode_cuisine.dart';

class EcranRecette extends StatefulWidget {
  const EcranRecette({super.key, required this.recette, this.portions, this.visiteur = false});

  EcranRecette.duRepas(Repas r, {Key? key}) : this(key: key, recette: r.recette, portions: r.portions);

  final Recette recette;
  final int? portions;
  final bool visiteur;

  @override
  State<EcranRecette> createState() => _EcranRecetteState();
}

class _EcranRecetteState extends State<EcranRecette> {
  late Recette _recette; // copie : ajuster les portions ne touche pas la base
  late int _portions;
  List<Adaptation> _adaptations = const [];
  String? _refus;
  bool _etapes = false;

  @override
  void initState() {
    super.initState();
    final profil = widget.visiteur ? null : context.read<ServiceAuthentification>().utilisateurCourant?.profil;
    _recette = widget.recette.copie(context.read<DepotDonnees>());
    _portions = widget.portions ?? profil?.nbPersonnes ?? _recette.portions;
    _recette.ajusterPortions(_portions);
    _verifier();
  }

  Future<void> _verifier() async {
    final p = widget.visiteur ? null : context.read<ServiceAuthentification>().utilisateurCourant?.profil;
    if (p == null) return;
    final service = context.read<ServicePlanning>();
    final refus = await service.raisonDuRefus(widget.recette, p);
    final adaptations = await service.adaptationsPour(widget.recette, p);
    if (!mounted) return;
    setState(() {
      _refus = refus;
      _adaptations = adaptations;
    });
  }

  void _changerPortions(int n) => setState(() {
        _portions = n;
        _recette.ajusterPortions(n);
      });

  void _ouvrir(Widget ecran) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ecran));

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 12),
                children: [
                  _entete(),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Espaces.marge),
                    child: Column(spacing: 14, children: _contenu()),
                  ),
                ],
              ),
            ),
            PiedFixe(children: [_action()]),
          ],
        ),
      );

  Widget _entete() {
    final taille = (MediaQuery.sizeOf(context).width * .64).clamp(180.0, 290.0);
    return Coulee(
      teinte: Teinte.cobalt,
      depasse: taille * .45,
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(10, 10, 10, 0),
            child: Align(alignment: Alignment.centerLeft, child: BoutonRetour(sur: Teinte.cobalt)),
          ),
          Roule(child: Plat(recette: widget.recette, teinte: Teinte.miel, taille: taille)),
          const SizedBox(height: 22),
        ],
      ),
    );
  }

  List<Widget> _contenu() => [
        Text(widget.recette.titre, textAlign: TextAlign.center, style: Textes.titre(30)),
        Text(
          '${_recette.tempsPreparationMin} min · ${_recette.kcalParPortion} kcal par personne',
          textAlign: TextAlign.center,
          style: Textes.texte(16, couleur: Couleurs.doux),
        ),
        if (_refus != null)
          Info(
            key: const Key('recette-refusee'),
            ton: TonInfo.erreur,
            icone: LucideIcons.ban,
            child: Text('Pas pour votre famille. $_refus.'),
          )
        else if (_adaptations.isNotEmpty)
          Info(child: Text(_adaptations.map((a) => a.description).join('\n'))),
        Onglets<bool>(
          options: const [false, true],
          valeur: _etapes,
          libelle: (e) => e ? 'Étapes' : 'Ingrédients',
          onChanged: (e) => setState(() => _etapes = e),
        ),
        if (_etapes) ..._listeEtapes() else _ingredients(),
        if (_credits() case final c?) Text(c, key: const Key('credits-recette'), style: Textes.aide),
      ];

  /// « Recette : Wikibooks (CC BY-SA 4.0). Photo : Jean Dupont, CC BY 2.0. »
  String? _credits() {
    final o = widget.recette.origine;
    final s = o['source'] as Map<String, dynamic>?;
    final p = o['photo'] as Map<String, dynamic>?;
    final parties = [
      if (s != null) 'Recette : ${s['nom']}${s['licence'] == null ? '' : ' (${s['licence']})'}.',
      if (p != null) 'Photo : ${p['auteur'] ?? 'auteur inconnu'}, ${p['licence'] ?? ''}.',
      if (!_etapes && _creditsIngredients().isNotEmpty) 'Photos des ingrédients (Wikimedia Commons) : ${_creditsIngredients().join(' ; ')}.',
    ];
    return parties.isEmpty ? null : parties.join(' ');
  }

  Iterable<String> _creditsIngredients() => {
        for (final l in _recette.lignes)
          if (l.ingredient.creditPhoto case final c?) '${l.ingredient.nom} : $c',
      };

  Widget _ingredients() => Bloc(
        child: Column(
          children: [
            Row(
              spacing: 8,
              children: [
                Expanded(child: Text('$_portions portion${_portions > 1 ? 's' : ''}', style: Textes.corpsFort)),
                BoutonRond(
                  key: const Key('portion-moins'),
                  icone: LucideIcons.minus,
                  nom: 'Une portion de moins',
                  taille: 48,
                  onPressed: _portions > 1 ? () => _changerPortions(_portions - 1) : null,
                ),
                BoutonRond(
                  key: const Key('portion-plus'),
                  icone: LucideIcons.plus,
                  nom: 'Une portion de plus',
                  taille: 48,
                  teinte: Teinte.miel,
                  onPressed: _portions < 12 ? () => _changerPortions(_portions + 1) : null,
                ),
              ],
            ),
            for (final l in _recette.lignes)
              Container(
                constraints: const BoxConstraints(minHeight: 46),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: Couleurs.trait))),
                child: Row(
                  spacing: 12,
                  children: [
                    PhotoIngredient(l.ingredient, taille: 36),
                    Expanded(child: Text(l.ingredient.nom, style: Textes.corps)),
                    Text(formaterQuantite(l.quantite, l.unite), style: Textes.corpsFort),
                  ],
                ),
              ),
          ],
        ),
      );

  List<Widget> _listeEtapes() => [
        for (final e in _recette.etapes)
          Bloc(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Text('${e.ordre}', style: Textes.titre(24, couleur: Couleurs.vert)),
                Expanded(
                  child: Text(
                    _adaptations.where((a) => a.ordreEtape == e.ordre).firstOrNull?.instruction ?? e.instruction,
                    style: Textes.texte(15.5),
                  ),
                ),
              ],
            ),
          ),
      ];

  Widget _action() {
    if (widget.visiteur) {
      return Bouton(libelle: 'Créer un compte', onPressed: () => _ouvrir(const EcranInscription()));
    }
    return Bouton(
      key: const Key('commencer'),
      libelle: 'Commencer',
      onPressed: _refus != null
          ? null
          : () => _ouvrir(EcranModeCuisine(recette: widget.recette, adaptations: _adaptations)),
    );
  }
}
